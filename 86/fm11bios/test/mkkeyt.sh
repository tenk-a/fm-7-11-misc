#!/bin/bash
# mkkeyt.sh OUT.d77 : a boot disk (MS-DOS, XT DOSV) whose AUTOEXEC.BAT runs KEYT.COM (the keyboard check, no key needed to start it)
set -e
FB=$(readlink -f $(dirname $0)/..)
OUT=$(readlink -f $1)
MD=$FB/../MS-DOS/v4.0-FM11
W=$(dirname $OUT)/mkkeyt.$$
rm -rf $W
mkdir -p $W
cp $MD/bin/image/md11base/IO.SYS $MD/bin/image/md11base/MSDOS.SYS $MD/bin/image/md11base/COMMAND.COM $W/
cp $FB/bin/dos/FM11MODE.COM $W/
cp $FB/bin/test/keyt.COM $W/KEYT.COM
printf 'REM FM11=XT DOSV\r\nFILES=20\r\n' > $W/CONFIG.SYS
S=$(tail -c 1024 $FB/bin/unified/fmbios.bin | head -c 1000 | od -An -v -tu1 | awk '{ for (i = 1; i <= NF; i++) s += $i } END { printf "%04X", s % 65536 }')
printf '@ECHO OFF\r\nECHO KEYM must be %s\r\nKEYT\r\n' $S > $W/AUTOEXEC.BAT
$FB/cmds/mkfm11dos build $W.img --stage0 $FB/bin/unified/fmboot.bin --msboot $MD/../v4.0/src/BOOT/MSBOOT.BIN --shim $FB/bin/unified/fmbios.bin --sector1024 --tree $W | tail -1
$FB/cmds/mkfm11dos d77 $W.img $OUT
rm -rf $W $W.img
