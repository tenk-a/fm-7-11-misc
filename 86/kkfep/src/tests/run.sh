#!/bin/sh
# run.sh: the asm engine (KKTEST.COM in DOSBox-X) against kkref on the same keys (WSL, from src/)
B=../bin
K=../../../tools/kkdic
mkdir -p ../build/test
W=$(cd ../build/test && pwd)
cp $B/KKTEST.COM $W/
cp ${DIC:-$B/KKDIC.DIC} $W/KKDIC.DIC
all=0

check() {
    keep=$1
    mode=$2
    shift 2
    cat "$@" | tr -d '\r' | cut -f1 > $W/keys.txt
    $K/bin/kkref $keep -b $W/KEYS.BIN $W/KKDIC.DIC < $W/keys.txt | grep -a -v '^  ' > $W/expect.txt
    rm -f $W/OUT.TXT
    arg=$mode
    [ -n "$keep" ] && arg="$arg K"
    (cd $W && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout -s KILL 120 dosbox-x -silent -fastlaunch \
        -set "cpu cycles=max" -c "mount c ." -c "c:" -c "KKTEST KKDIC.DIC KEYS.BIN $arg > OUT.TXT" > ../dosbox.log 2>&1)
    if [ ! -f $W/OUT.TXT ]; then
        echo "no OUT.TXT (see ../build/dosbox.log)"
        all=1
        return
    fi
    tr -d '\r' < $W/OUT.TXT > $W/got.txt
    n=0
    ng=0
    exec 3< $W/expect.txt 4< $W/got.txt
    while IFS= read -r keys; do
        IFS= read -r want <&3
        IFS= read -r got <&4
        n=$((n + 1))
        if [ "$want" != "$got" ]; then
            ng=$((ng + 1))
            echo "NG $keys"
            echo "   C:   $(printf '%s' "$want" | iconv -f CP932 -t UTF-8 2>/dev/null)"
            echo "   asm: $(printf '%s' "$got" | iconv -f CP932 -t UTF-8 2>/dev/null)"
        fi
    done < $W/keys.txt
    exec 3<&- 4<&-
    echo "$* $keep $mode: $((n - ng))/$n same"
    [ $ng -eq 0 ] || all=1
}

check "" "" $K/src/tests/conv.txt tests/extra.txt
check -k "" tests/learn.txt
check "" D2 $K/src/tests/conv.txt tests/extra.txt
check -k D2 tests/learn.txt
check "" E $K/src/tests/conv.txt tests/extra.txt
check "" E3 $K/src/tests/conv.txt tests/extra.txt
check "" "E3 D2" $K/src/tests/conv.txt tests/extra.txt
check -k "E3 D2" tests/learn.txt
exit $all
