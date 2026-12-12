#!/bin/sh
# run.sh BINDIR: run tests/conv.txt through kkref and compare (UTF-8 expected)
B=$1
T=$(dirname "$0")
ok=0
ng=0
tr -d '\r' < "$T/conv.txt" | while IFS='	' read -r keys want; do
    got=$("$B/kkref" "$B/KKDIC.DIC" "$keys" | head -1 | iconv -f CP932 -t UTF-8)
    if [ "$got" = "$want" ]; then
        echo "ok   $want"
    else
        echo "NG   $want <- $got   ($keys)"
    fi
done
