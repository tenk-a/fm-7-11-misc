#!/bin/bash
# mkio.sh [-s 1024|512|256] [SHIMDIR] OUT.d77 : disk and console timing disk, runs by itself (AUTOEXEC.BAT -> RES.TXT on the screen)
set -e
FB=$(readlink -f $(dirname $0)/..)
SEC=1024
if [ "$1" = -s ]; then SEC=$2; shift 2; fi
case $SEC in
1024) SH=$FB/bin/unified; OPT=--sector1024 ;;
512) SH=$FB/bin/unified-512; OPT=--sector512 ;;
*) SH=$FB/bin/unified-256; OPT= ;;
esac
if [ $# -ge 2 ]; then SH=$(readlink -f $1); shift; fi
OUT=$(readlink -f $1)
cd $FB/../MS-DOS/v4.0-FM11
W=$(dirname $OUT)/mkio.$$
rm -rf $W
mkdir -p $W/tree
for f in IO.SYS MSDOS.SYS COMMAND.COM FM11MODE.COM FC.EXE MEM.EXE; do cp bin/image/md11xtdv/$f $W/tree/; done
printf 'REM FM11=XT AX\r\nFILES=20\r\n' > $W/tree/CONFIG.SYS
: > $W/tree/KJ.TXT
for i in $(seq 1 60); do
  printf 'Line %03d \x8a\xbf\x8e\x9a\x83\x65\x83\x58\x83\x67 \xb6\xc0\xb6\xc5 \x5c100 \x93\xfa\x96\x7b\x8c\xea\x82\xcc\x95\x5c\x8e\xa6 The quick brown fox jumps over\r\n' $i >> $W/tree/KJ.TXT
  printf 'abcdefghijklmnopqrstuvwxyz 0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZ %03d\r\n' $i >> $W/tree/KJ.TXT
done
i=0
while [ $i -lt 2500 ]; do printf 'block %05d 0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQR\r\n' $i; i=$((i + 1)); done > $W/tree/BIG.BIN
T() { printf '%s\r\n' "$@"; }
T '@ECHO OFF' 'PATH A:\' 'TM REM' 'CLS' 'TM DIR' 'CLS' 'TM TYPE KJ.TXT' 'CLS' 'TM COPY BIG.BIN NUL' 'TM COPY BIG.BIN X.BIN' 'TM COPY X.BIN NUL' \
  'TM VPOL' 'TM VPOL L' 'TTYT >> RES.TXT' 'FC /B BIG.BIN X.BIN >> RES.TXT' 'MEM >> RES.TXT' 'CLS' 'TYPE RES.TXT' > $W/tree/AUTOEXEC.BAT
for t in tm vpol ttyt; do cp $FB/bin/test/$t.COM $W/tree/$(echo $t | tr a-z A-Z).COM; done
$FB/cmds/mkfm11dos build $W/p.img --stage0 $SH/fmboot.bin --msboot ../v4.0/src/BOOT/MSBOOT.BIN --shim $SH/fmbios.bin $OPT --tree $W/tree | tail -1
$FB/cmds/mkfm11dos d77 $W/p.img $OUT
rm -rf $W
