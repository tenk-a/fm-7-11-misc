#!/bin/sh
# mksteps.sh IN.d77 OUT.d77 - a test boot disk: IN (mkfm11dos --sector1024) with the stage 0 and the shim of -DSTEPS, which shows the steps of its init
# (the environment STOP=letter: it stops there)
set -e
here=$(cd "$(dirname "$0")" && pwd)
in=$(realpath "$1"); out=$(realpath -m "$2")
cd "$here/.."
mkdir -p build/work
nasm -f bin -DUNIFIED -DDEFCFG=2 -DVRAMTOP=640 -DSEC1024 -DSTEPS -o build/work/steps_b.bin src/fmbios.asm
nasm -f bin -DUNIFIED -DSEC1024 -o build/work/steps_0.bin src/fmboot.asm
nasm -f bin ${STOP:+-DSTOP="'$STOP'"} -o build/work/steps_h.bin test/asm/steps.asm
cp "$in" "$out"; chmod u+w "$out"
# the track 152 and 153 of 8 sectors of 1024 bytes, each behind a header of 16 bytes: put SRC SKIP COUNT TRACK OFFSET, in pieces of 256 bytes
base=$((0x2B0 + 152 * 8 * 1040))
put() {
	i=0
	while [ $i -lt $3 ]; do
		o=$(($5 + i * 256))
		dd if="$1" of="$out" bs=1 skip=$((($2 + i) * 256)) count=256 conv=notrunc status=none \
			seek=$((base + ($4 - 152) * 8 * 1040 + o / 1024 * 1040 + 16 + o % 1024))
		i=$((i + 1))
	done
}
# the stage 0 behind the BPB
dd if=build/work/steps_0.bin of="$out" bs=1 skip=62 count=450 seek=$((0x2B0 + 16 + 62)) conv=notrunc status=none
put build/work/steps_b.bin 0 32 152 0
put build/work/steps_b.bin 32 13 153 0
put build/work/steps_h.bin 0 1 153 3328
put build/work/steps_b.bin 45 10 153 3584
