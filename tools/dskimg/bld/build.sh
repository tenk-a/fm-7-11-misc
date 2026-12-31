#!/bin/sh
# build.sh [PC98|PCAT|FM11|LINUX]: the DOS versions with Open Watcom on Linux (WATCOM = its folder), LINUX with cc
set -e
T=${1:-PC98}
case $T in
PC98) HW=hw_pc98.c ;;
PCAT) HW=hw_pcat.c ;;
FM11) HW=hw_fm11.c ;;
LINUX) HW=hw_linux.c ;;
*) echo "usage: build.sh [PC98|PCAT|FM11|LINUX]" >&2; exit 1 ;;
esac
cd "$(dirname "$0")/../src"
O=../bin/$T
B=../build/$T
mkdir -p $O $B
if [ $T = LINUX ]; then
    CC="${CC:-cc} -std=gnu99 -O2 -Wall -Wextra -DLINUX"
    $CC -o $O/dskimg_r dskimg_r.c dskcore.c track.c deflate.c zipfile.c $HW
    $CC -o $O/dskimg_w dskimg_w.c dskcore.c track.c inflate.c zipfile.c $HW
    $CC -o $O/dskcpy dskcpy.c dskcore.c track.c $HW
    $CC -o $O/dskfmt dskfmt.c dskcore.c track.c mkfs.c $HW
    exit 0
fi
[ -x "$WATCOM/binl64/wcl" ] || { echo "build.sh: WATCOM is not an Open Watcom folder" >&2; exit 1; }
export PATH=$WATCOM/binl64:$PATH INCLUDE=$WATCOM/h
CC="wcl -q -bt=dos -ms -za99 -wx -ox -k4096 -D$T"
SYSC=
[ $T = FM11 ] && SYSC="sys.c fmsys.c"
$CC -fe=$O/dskimg_r.exe dskimg_r.c dskcore.c track.c deflate.c zipfile.c $HW -fo=$B/
$CC -fe=$O/dskimg_w.exe dskimg_w.c dskcore.c track.c inflate.c zipfile.c $HW -fo=$B/
$CC -fe=$O/dskcpy.exe dskcpy.c dskcore.c track.c $HW -fo=$B/
$CC -fe=$O/dskfmt.exe dskfmt.c dskcore.c track.c mkfs.c $SYSC $HW -fo=$B/
if [ $T = FM11 ]; then
    $CC -fe=$O/format.exe format.c fmsys.c dskcore.c track.c mkfs.c $HW -fo=$B/
    $CC -fe=$O/sys.exe sysmain.c sys.c fmsys.c dskcore.c track.c $HW -fo=$B/
fi
