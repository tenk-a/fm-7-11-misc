#!/bin/sh
# run.sh [msdosImg2file path] - extract fixtures and compare with expected
cd "$(dirname "$0")/../.." || exit 1
BIN=${1:-bin/msdosImg2file}
FX=build/fx
OUT=build/out
fail=0
rm -rf $OUT; mkdir -p $OUT

ok()   { echo "  ok   : $1"; }
ng()   { echo "  FAIL : $1"; fail=$((fail+1)); }

same() {
    d=$1; shift
    for f in "$@"; do
        if [ -f "$FX/expected/$f" ] && cmp -s "$FX/expected/$f" "$d/$f"; then :; else ng "$d/$f differs or is missing"; return; fi
    done
    ok "$d: files identical"
}

ALL="README.TXT BIG.BIN SUB/INNER.TXT SUB/DEEP/X.DAT ZERO.TXT"

for img in fd144.img fd720.img fd720.d77 pc98_2hd.img pc98_2hd.d88 fd2d256.img fd2d256.d77; do
    n=$(echo $img | tr . _)
    "$BIN" get -q -d$OUT/$n $FX/$img >/dev/null 2>$OUT/$n.err
    rc=$?
    [ $rc -eq 0 ] && ok "$img: exit status 0" || ng "$img: exit status $rc"
    same $OUT/$n $ALL
done
"$BIN" get -q -L -d$OUT/lfn $FX/fd144.img && cmp -s "$FX/expected/Long File Name.txt" "$OUT/lfn/Long File Name.txt" && ok "long file name" || ng "long file name"

"$BIN" get -q -d$OUT/hdd $FX/hdd.img && same $OUT/hdd $ALL
"$BIN" get -q -p1 -d$OUT/hdd1 $FX/hdd.img && same $OUT/hdd1 $ALL
"$BIN" get -q -o$((63*512)) -d$OUT/hdd2 $FX/hdd.img && same $OUT/hdd2 $ALL
"$BIN" get -q -o0 -p1 -d$OUT/hdd3 $FX/hdd.img 2>/dev/null && same $OUT/hdd3 $ALL || ng "-o0 -p1 on an MBR disk"
"$BIN" get -q -p1 -d$OUT/hdd4 $FX/imi-hdd0.img 2>/dev/null && same $OUT/hdd4 $ALL || ng ".imi offset=0 with -p1"
"$BIN" check -q -p1 $FX/fd144.img >/dev/null 2>&1; [ $? -eq 1 ] && ok "-p on a floppy fails" || ng "-p on a floppy"
"$BIN" check -q -o0 $FX/fd720.d77 >/dev/null 2>&1; [ $? -eq 1 ] && ok "-o on a D88 fails" || ng "-o on a D88"
JP=$(printf '\346\227\245\346\234\254\350\252\236\343\201\256\351\225\267\343\201\204\345\220\215\345\211\215.txt')
"$BIN" get -q -L -d$OUT/lfnjp $FX/lfnjp.img && cmp -s $FX/expected/README.TXT "$OUT/lfnjp/$JP" && ok "Japanese long file name" || ng "Japanese long file name"

"$BIN" get -q -d$OUT/path $FX/fd144.img sub/deep readme.txt && same $OUT/path README.TXT SUB/DEEP/X.DAT
"$BIN" get -q -D -d$OUT/imgdir $FX/fd720.d77 && same $OUT/imgdir/fd720 $ALL

chk() {
    name=$1; want=$2; text=$3; shift 3
    "$BIN" check "$@" >$OUT/$name.out 2>$OUT/$name.err
    rc=$?
    [ $rc -eq $want ] && ok "$name: exit status $rc" || ng "$name: exit status $rc (wanted $want)"
    if [ -n "$text" ]; then grep -q "$text" $OUT/$name.err && ok "$name: reports '$text'" || { ng "$name: no '$text'"; cat $OUT/$name.err; }; fi
}
chk imh        2 "BIG.BIN"                   $FX/fd144-bad.img
chk imh_e      2 "BIG.BIN"                   -e$FX/other-name.imh $FX/fd144.img
chk fatbad     2 "FAT error"                 $FX/fd144-fatbad.img
chk fat1bad    0 ""                          $FX/fd144-fat1bad.img
chk dirbad     2 "directory error"           $FX/fd144-dirbad.img
chk chain      2 "broken chain"              $FX/fd144-chain.img
chk d88bad     2 "BIG.BIN"                   $FX/pc98_2hd-bad.d88
chk d2dbad     2 "BIG.BIN"                   $FX/fd2d256-bad.d77
chk noroot     1 "root directory"            $FX/fd720-1024.d77
chk clean      0 ""                          $FX/fd144.img
chk imi_imh    2 "BIG.BIN"                   $FX/imi-img.img
"$BIN" get -q -d$OUT/imihdd $FX/imi-hdd.img && same $OUT/imihdd $ALL
"$BIN" info $FX/imi-img.img 2>&1 | grep -q "tool=dskimg_r 1.0" && ok "info shows the .imi" || ng "info does not show the .imi"
chk zip_imh    2 "BIG.BIN"                   $FX/fd144-bad.zip
chk zip_imi    2 "BIG.BIN"                   $FX/imi-img.zip
for z in fd144-bad.zip imi-img.zip stream.zip clean.zip; do
    n=$(echo $z | tr . _)
    "$BIN" get -q -d$OUT/$n $FX/$z >/dev/null 2>&1
    case $z in stream.zip|clean.zip) same $OUT/$n $ALL;; *) [ -f $OUT/$n/README.TXT ] && ok "$z: files written" || ng "$z: no files";; esac
done
"$BIN" get -q -k -d$OUT/skip $FX/fd144-bad.img >/dev/null 2>&1
[ ! -f $OUT/skip/BIG.BIN ] && [ -f $OUT/skip/README.TXT ] && ok "-k skips only the damaged file" || ng "-k"
"$BIN" get -q -d$OUT/keep $FX/fd144-bad.img >/dev/null 2>&1
[ -f $OUT/keep/BIG.BIN ] && ok "damaged file written without -k" || ng "damaged file not written"

H=$FX/h68
H68="README.TXT BIG.BIN LONGNAMEFILE_1234.DOC ZERO.TXT SUB/INNER.TXT SUB/DEEPDIRECTORY_NAME/X.DAT"
hget() {
    n=$1; img=$2; shift 2
    "$BIN" get -q "$@" -d$OUT/$n $H/$img readme.txt big.bin longnamefile_1234.doc zero.txt sub >/dev/null 2>$OUT/$n.err
    rc=$?
    [ $rc -eq 0 ] || { ng "$n: exit status $rc"; return; }
    for f in $H68; do cmp -s "$H/expected/$f" "$OUT/$n/$f" || { ng "$n: $f differs or is missing"; return; }; done
    ok "$n: Human68k files identical"
}
hget h2hd    h68_2hd.xdf
hget h2hddim h68_2hd.dim
hget h2hdd88 h68_2hd.d88
hget h2hde   h68_2hde.xdf
hget h2hq    h68_2hq.xdf
hget h2hqdim h68_2hq.dim
hget h2hda   h68_2hda.xdf
hget hsasi   h68_sasi.hdf
hget hscsi   h68_scsi.hds
hget hscsio  h68_scsi.hds -o32768
hget hsasif  h68_sasi.hdf -fsasi
hget hsasio0 h68_sasi.hdf -o0 -fsasi
hget hsasiop h68_sasi.hdf -o$((0x2100)) -fsasi
hget hscsiop h68_scsi.hds -o32768 -fscsi
"$BIN" get -q -p2 -d$OUT/hscsi2 $H/h68_scsi.hds && cmp -s $H/expected_p2.txt $OUT/hscsi2/P2.TXT && ok "SCSI partition 2" || ng "SCSI partition 2"
"$BIN" get -q -o0 -fscsi -p2 -d$OUT/hscsi3 $H/h68_scsi.hds && cmp -s $H/expected_p2.txt $OUT/hscsi3/P2.TXT && ok "-o0 -fscsi -p2" || ng "-o0 -fscsi -p2"
"$BIN" tree $H/h68_2hd.xdf >$OUT/h68tree.out 2>&1
LC_ALL=C grep -qF -f $H/expected/jpname.txt $OUT/h68tree.out && ok "Shift_JIS 8+8+3 name" || ng "Shift_JIS 8+8+3 name"
"$BIN" tree -xdos $H/h68_2hd.xdf 2>&1 | grep -q "LONGNAME.DOC" && ok "-xdos: 8+3 names" || ng "-xdos"
"$BIN" info $H/h68_sasi.hdf | grep -q "FAT16 (big-endian)" && ok "SASI: FAT16 big-endian" || ng "SASI: FAT16 big-endian"
"$BIN" check -q -b16le $H/h68_sasi.hdf >/dev/null 2>&1; [ $? -eq 2 ] && ok "-b16le breaks the chains" || ng "-b16le"
"$BIN" check -q -fsasi $H/h68_2hd.xdf >/dev/null 2>&1; [ $? -eq 1 ] && ok "-fsasi on a floppy fails" || ng "-fsasi on a floppy"

echo
[ $fail -eq 0 ] && echo "all ok" || echo "$fail FAILED"
exit $fail
