#!/bin/sh
# gen09 - assemble the 6809 routines (as63) into src/*eng.inc as NASM db lines
set -e
cd "$(dirname "$0")/.."
T=build/work
gen() {
    ${AS09:-as63} -8 -o=$T/gen09.bin src/$1.s09 >/dev/null
    {
        echo "; generated from $1.s09 (tools/gen09.sh, as63 -8): the sub CPU routine"
        echo "$2:"
        xxd -i $T/gen09.bin | grep 0x | sed 's/^ */        db /;s/,$//'
        echo "$2len equ \$ - $2"
    } > src/$3
    echo "$1: $(wc -c < $T/gen09.bin) bytes"
}
gen fmkj kj_eng fmkjeng.inc
gen fmxt xt_eng fmxteng.inc
gen fmstr str_eng fmstreng.inc
gen fmgx gx_eng fmgxeng.inc
