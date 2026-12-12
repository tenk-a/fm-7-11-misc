#!/bin/bash
# mkansi.sh md|ed OUT.d77 : the md11xtdv / ed11xtdv disk with the FMANSI.SYS tests ESCT.COM, FFT.COM and KEYS.COM added
set -e
FB=$(readlink -f $(dirname $0)/..)
OUT=$(readlink -f $2)
if [ "$1" = ed ]; then
  TREE=$FB/../edrdos/fm11/bin/image/ed11xtdv
  BOOT=$FB/bin/boot/edrboot.bin
else
  TREE=$FB/../MS-DOS/v4.0-FM11/bin/image/md11xtdv
  BOOT=$FB/../MS-DOS/v4.0/src/BOOT/MSBOOT.BIN
fi
W=$(dirname $OUT)/mkansi.$$
rm -rf $W
cp -r $TREE $W
for t in esct fft keys; do cp $FB/bin/test/$t.COM $W/$(echo $t | tr a-z A-Z).COM; done
$FB/cmds/mkfm11dos build $W.img --stage0 $FB/bin/unified/fmboot.bin --msboot $BOOT --shim $FB/bin/unified/fmbios.bin --sector1024 --tree $W | tail -1
$FB/cmds/mkfm11dos d77 $W.img $OUT
rm -rf $W $W.img
