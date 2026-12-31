#!/bin/sh
# basic.sh [dskcnv path] - extract the fixtures and compare the files
cd "$(dirname "$0")/../.." || exit 1
BIN=${1:-bin/dskcnv}
FX=build/basic
OUT=build/obas
fail=0
rm -rf $OUT; mkdir -p $OUT

ok() { echo "  ok   : $1"; }
ng() { echo "  FAIL : $1"; fail=$((fail+1)); }
rc() { [ "$2" -eq "$3" ] && ok "$1: exit status $3" || ng "$1: exit status $2, not $3"; }

same() {
    d=$1; shift
    while [ $# -gt 0 ]; do
        cmp -s "$FX/expected/$1" "$d/$2" || { ng "$d/$2 differs or is missing"; return; }
        shift 2
    done
    ok "$d: files identical"
}

KANA=$(printf '\357\275\266\357\276\205%%8A\357\275\277%%81')
KANJ=$(printf '\357\275\266\357\276\205\346\274\242%%81')
for f in f2d f2dd f2hd n1d n2d n2dd n2hd; do
    case $f in
    f*) x=f; l="f_text TEXT f_prog PROG f_mach MACH f_rand RAND"; sys=F-BASIC;;
    *)  x=n; l="n_text TEXT.ASC n_prog PROG.BAS n_mach MACH.BIN n_rand RAND.DAT"; sys=N88-BASIC;;
    esac
    med=$(echo $f | cut -c2- | tr d D | tr h H)
    for e in img d88; do
        "$BIN" get -q -d$OUT/$f$e $FX/img/$f.$e; rc "$f.$e" $? 0
        same $OUT/$f$e $l name1 A%2FB%3AC%2A name2 "a%2Fb%3Ac%2A~2" name3 "$KANA"
        "$BIN" get -q -k -d$OUT/$f${e}j $FX/img/$f.$e && same $OUT/$f${e}j name3 "$KANJ"
        "$BIN" info $FX/img/$f.$e >$OUT/i; grep -q "^system *: $sys" $OUT/i && grep -q "^media *: $med\$" $OUT/i && ok "$f.$e: $sys $med" || ng "$f.$e: wrong format"
        "$BIN" check -q $FX/img/${f}bad.$e 2>$OUT/e; rc "${f}bad.$e" $? 2
        grep -q "^7 files, 1 damaged" $OUT/e && ok "${f}bad.$e: 1 damaged" || ng "${f}bad.$e: $(cat $OUT/e)"
    done
    "$BIN" check $FX/img/${f}chn.img 2>$OUT/e; rc "${f}chn.img" $? 2
    grep -q "chain loop" $OUT/e && ok "${f}chn.img: chain loop" || ng "${f}chn.img: no chain loop"
    "$BIN" ls $FX/img/${f}new.img 2>$OUT/e; rc "${f}new.img" $? 0
    grep -q "^0 files" $OUT/e && ok "${f}new.img: no files" || ng "${f}new.img: $(cat $OUT/e)"
done
(cd $OUT && "$BIN" get -q -D ../basic/img/f2d.d88 TEXT) && cmp -s $FX/expected/f_text $OUT/f2d/TEXT && [ ! -e $OUT/f2d/PROG ] && ok "-D and a file name" || ng "-D and a file name"
"$BIN" get -q -s -d$OUT/k $FX/img/f2dbad.d88 2>/dev/null; [ ! -e $OUT/k/TEXT ] && [ -e $OUT/k/PROG ] && ok "-s" || ng "-s"
"$BIN" get -q -w -l -d$OUT/w $FX/img/n2hd.d88; [ "$(wc -c < $OUT/w/mach.bin)" -eq 5120 ] && ok "-w -l" || ng "-w -l"
"$BIN" ls -xn88 $FX/img/f2d.img 2>/dev/null; rc "-xn88 for an F-BASIC disk" $? 1
"$BIN" ls -c16 -t4 $FX/img/f2dd.img >/dev/null 2>&1; rc "-c16 -t4" $? 0
[ $fail -eq 0 ] && echo "all ok" || { echo "$fail failed"; exit 1; }
