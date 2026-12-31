#!/bin/sh
# new.sh [dskcnv path] - make images, read them back, and convert them
cd "$(dirname "$0")/../.." || exit 1
BIN=${1:-bin/dskcnv}
IN=build/newin
OUT=build/newout
fail=0
rm -rf $IN $OUT; mkdir -p $IN/SUB/DEEP $OUT

ok() { echo "  ok   : $1"; }
ng() { echo "  FAIL : $1"; fail=$((fail+1)); }
same() { diff -r "$2" "$3" >$OUT/diff 2>&1 && ok "$1" || { ng "$1"; head -5 $OUT/diff; }; }

awk 'BEGIN { for (i = 0; i < 300; i++) printf "LINE %d      WIDE   TEXT\n", i }' >$IN/LONG.TXT
printf 'HELLO\nWORLD\n' >$IN/HELLO.TXT
head -c 30000 bin/dskcnv | tail -c 25000 >$IN/BIG.BIN
printf 'IN\n' >$IN/SUB/IN.TXT
head -c 3000 bin/dskcnv >$IN/SUB/DEEP/X.DAT
printf '' >$IN/EMPTY.TXT
i=0; while [ $i -lt 20 ]; do echo $i >$IN/SUB/F$i.TXT; i=$((i+1)); done
FLAT=build/newflat; rm -rf $FLAT; mkdir -p $FLAT; cp $IN/*.* $FLAT; rm $FLAT/EMPTY.TXT

make() {
    sys=$1; med=$2; src=$3; ext=$4; n=$sys-$med.$ext; shift 4
    "$BIN" new -q -X$sys -g$med -nTESTVOL $OUT/$n $src || { ng "$n: new"; return; }
    got=$("$BIN" info $OUT/$n | sed -n 's/^system *: //p')
    "$BIN" get -q "$@" -d$OUT/$n.d $OUT/$n 2>$OUT/e || { ng "$n: get"; cat $OUT/e; return; }
    case "$sys $got" in
    dos\ MS-DOS*|human\ X68000*|os9\ OS-9*|flex\ FLEX*|uniflex\ UniFLEX*|fbasic\ F-BASIC*|n88\ N88-BASIC*) ;;
    *) ng "$n: taken for $got"; return;;
    esac
}
for m in 2hd 2hc 2hq 2dd 2dd8 2d 2d8 fm2hd fm2hd512 fm2hd256 fm2d mb2hd 10M 40M; do
    e=d88; case $m in *M) e=img;; esac
    make dos $m $IN $e && same "dos $m" $IN $OUT/dos-$m.$e.d
done
for m in 2hd 2hc 2hq 2hde 2dd 2dd8; do make human $m $IN xdf && same "human $m" $IN $OUT/human-$m.xdf.d; done
for m in 2d 2dd 2hd mb2hd coco35 coco40 coco80 10M; do
    e=d88; case $m in *M) e=img;; esac
    make os9 $m $IN $e && same "os9 $m" $IN $OUT/os9-$m.$e.d
done
for m in 2d 2dd 2hd mb2hd 10M; do
    e=d88; case $m in *M) e=img;; esac
    make uniflex $m $IN $e && rm -f $OUT/uniflex-$m.$e.d/.badblocks && same "uniflex $m" $IN $OUT/uniflex-$m.$e.d
done
for m in 2d 2dd 2hd mb2hd ss35 ss40 ds40 ds80 1M; do
    make flex $m $FLAT img
    cmp -s $FLAT/LONG.TXT $OUT/flex-$m.img.d/LONG.TXT && cmp -s -n 25000 $FLAT/BIG.BIN $OUT/flex-$m.img.d/BIG.BIN && ok "flex $m" || ng "flex $m"
done
for s in fbasic n88; do for m in 2d 2dd 2hd 1d; do
    [ $s$m = fbasic1d ] && continue
    make $s $m $FLAT d88
    b=BIG.BIN; l=LONG.TXT; h=HELLO.TXT
    [ $s = fbasic ] && h=HELLO.TX
    cmp -s $FLAT/LONG.TXT $OUT/$s-$m.d88.d/$l && cmp -s $FLAT/HELLO.TXT $OUT/$s-$m.d88.d/$h && cmp -s -n 25000 $FLAT/$b $OUT/$s-$m.d88.d/$b && ok "$s $m" || ng "$s $m"
done; done

for f in dos-fm2hd.d88 human-2hd.xdf os9-2hd.d88 uniflex-2hd.d88 n88-2hd.d88 dos-2hq.d88; do
    "$BIN" conv -q $OUT/$f $OUT/c1.img && "$BIN" conv -q $OUT/c1.img $OUT/c2.d88 && "$BIN" conv -q $OUT/c2.d88 $OUT/c3.img || { ng "conv $f"; continue; }
    cmp -s $OUT/c1.img $OUT/c3.img && "$BIN" check -q $OUT/c2.d88 && ok "conv $f" || ng "conv $f"
done
for g in dos:2d256 dos:80x2x10x512 dos:77x2x26x256,26x128 human:80x2x10x512 os9:80x1x18x256 os9:2hd256:26x128 uniflex:80x2x9x512; do
    s=${g%%:*}; m=${g#*:}
    make $s $m $IN d88 && rm -f $OUT/$s-$m.d88.d/.badblocks && same "$s $m" $IN $OUT/$s-$m.d88.d
done
for g in flex:35x2x18x256 flex:77x2x16x512 fbasic:2d256; do
    s=${g%%:*}; m=${g#*:}; d=$OUT/$s-$m.d88.d
    make $s $m $FLAT d88
    cmp -s $FLAT/LONG.TXT $d/LONG.TXT && cmp -s -n 25000 $FLAT/BIG.BIN $d/BIG.BIN && ok "$s $m" || ng "$s $m"
done
"$BIN" new -q -Xn88 -g77x2x8x1024 $OUT/n.d88 $FLAT 2>/dev/null; [ $? -eq 1 ] && ok "n88 77x2x8x1024 fails" || ng "n88 77x2x8x1024"
for c in l list x t test i h; do
    case $c in x) a="-d$OUT/c";; *) a=;; esac
    case $c in h) "$BIN" $c >/dev/null;; *) "$BIN" $c -q $a $OUT/dos-2d256.d88 >/dev/null 2>&1;; esac && ok "command $c" || ng "command $c"
done
for p in dos:os9:2d os9:human:2hd human:uniflex:2hd uniflex:dos:2hq; do
    a=${p%%:*}; r=${p#*:}; b=${r%%:*}; m=${r#*:}; rm -rf $OUT/x
    src=$OUT/$a-2hd.d88; [ $a = human ] && src=$OUT/human-2hd.xdf
    "$BIN" conv -q -X$b -g$m $src $OUT/x-$b.d88 && "$BIN" get -q -d$OUT/x $OUT/x-$b.d88 || { ng "conv $p"; continue; }
    find $OUT/x -iname '*badbloc*' -exec rm -f {} +
    same "conv $p" $IN $OUT/x
done
for s in os9 flex uniflex; do
    rm -rf $OUT/t; "$BIN" new -q -a -X$s -g2d $OUT/t.d88 $FLAT/LONG.TXT $FLAT/HELLO.TXT && "$BIN" get -q -a -d$OUT/t $OUT/t.d88 LONG.TXT HELLO.TXT
    cmp -s $FLAT/LONG.TXT $OUT/t/LONG.TXT && cmp -s $FLAT/HELLO.TXT $OUT/t/HELLO.TXT && ok "$s -a" || ng "$s -a"
done
[ $fail -eq 0 ] && echo "all ok" || { echo "$fail failed"; exit 1; }
