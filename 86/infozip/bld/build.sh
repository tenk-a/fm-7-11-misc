#!/bin/sh
# build.sh: 16-bit DOS UNZIP.EXE and ZIP.EXE from the Info-ZIP sources (WSL)
set -e
P=$(cd "$(dirname "$0")/.." && pwd)
IZ=${INFOZIP:-$HOME/src/port/infozip}
export WATCOM=${WATCOM:-/mnt/c/WATCOM}
export PATH=$WATCOM/binl64:$PATH INCLUDE=$WATCOM/h
B=$P/build
mkdir -p "$B/u" "$B/z" "$P/bin"
OPT="-bt=DOS -ml -0 -zt -zq -s -oehiklrt"

cd "$IZ/unzip60"
CF="$OPT -DMSDOS -DASM_CRC"
o=
for n in unzip crc32 crypt envargs explode extract fileio globals inflate list match process ttyio unreduce unshrink zipinfo; do
	wcc $CF -fo="$B/u/$n.obj" $n.c
	o="$o,$B/u/$n.obj"
done
wcc $CF -fo="$B/u/msdos.obj" msdos/msdos.c
wasm -bt=DOS -ml -0 -zq -fo="$B/u/crc_i86.obj" msdos/crc_i86.asm
wlink option quiet system dos option el option map="$B/unzip.map" name "$P/bin/UNZIP.EXE" file "${o#,},$B/u/msdos.obj,$B/u/crc_i86.obj"

cd "$IZ/zip30"
CF="$OPT -DDOS -DMEDIUM_MEM -DDYN_ALLOC -DASM_CRC -DASMV"
AF="-bt=DOS -ml -0 -zq -DMEDIUM_MEM -DDYN_ALLOC"
o=
for n in zip crypt ttyio zipfile zipup util fileio deflate trees globals crc32; do
	wcc $CF -fo="$B/z/$n.obj" $n.c
	o="$o,$B/z/$n.obj"
done
wcc $CF -fo="$B/z/msdos.obj" msdos/msdos.c
wasm $AF -fo="$B/z/crc_i86.obj" msdos/crc_i86.asm
wasm $AF -fo="$B/z/match.obj" msdos/match.asm
wlink option quiet system dos option el option map="$B/zip.map" name "$P/bin/ZIP.EXE" file "${o#,},$B/z/msdos.obj,$B/z/crc_i86.obj,$B/z/match.obj"
cp "$IZ/unzip60/LICENSE" "$P/bin/UNZIP.LIC"
cp "$IZ/zip30/LICENSE" "$P/bin/ZIP.LIC"
ls -l "$P/bin"
