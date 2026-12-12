#!/bin/bash
# mkperf.sh [SHIMDIR] OUT.d77 : display timing disk (md11xtdv + TM/VCLS/VSCR/VPOL, KJ.TXT, RUN.BAT) with the shim of SHIMDIR
set -e
FB=$(readlink -f $(dirname $0)/..)
if [ $# -ge 2 ]; then SH=$(readlink -f $1); shift; else SH=$FB/bin/unified; fi
OUT=$(readlink -f $1)
FMGX=$SH/FMGX.COM
[ -f $FMGX ] || FMGX=$FB/bin/dos/FMGX.COM
cd $FB/../MS-DOS/v4.0-FM11
W=$(dirname $OUT)/mkperf.$$
rm -rf $W
mkdir -p $W
cp -r bin/image/md11xtdv $W/tree
rm -rf $W/tree/VZ $W/tree/KKDIC.DIC $W/tree/KKDIC.TXT $W/tree/KKFEP.* $W/tree/AUTOEXEC.BAT
printf 'REM FM11=XT AX\r\nFILES=20\r\n' > $W/tree/CONFIG.SYS
printf '@ECHO OFF\r\nPATH A:\\\r\n' > $W/tree/AUTOEXEC.BAT
: > $W/tree/KJ.TXT
for i in $(seq 1 60); do
  printf 'Line %03d \x8a\xbf\x8e\x9a\x83\x65\x83\x58\x83\x67 \xb6\xc0\xb6\xc5 \x5c100 \x93\xfa\x96\x7b\x8c\xea\x82\xcc\x95\x5c\x8e\xa6 The quick brown fox jumps over\r\n' $i >> $W/tree/KJ.TXT
  printf 'abcdefghijklmnopqrstuvwxyz 0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZ %03d\r\n' $i >> $W/tree/KJ.TXT
  printf '\x82\xa0\x82\xa2\x82\xa4\x82\xa6\x82\xa8\x82\xa9\x82\xab\x82\xad\x82\xaf\x82\xb1\x82\xb3\x82\xb5\x82\xb7\x82\xb9\x82\xbb\x82\xbd\x82\xbf\x82\xc2\x82\xc4\x82\xc6\x82\xc8\x82\xc9\x82\xca\x82\xcb\x82\xcc\x82\xcd\x82\xd0\x82\xd3\x82\xd6\x82\xd9\x82\xdc\x82\xdd\x82\xde\x82\xdf\x82\xe0 %03d\r\n' $i >> $W/tree/KJ.TXT
done
T() { printf '%s\r\n' "$@"; }
T 'TM REM' 'CLS' 'TM DIR' 'CLS' 'TM -DIR' 'CLS' 'TM TYPE KJ.TXT' 'CLS' 'TM -TYPE KJ.TXT' 'TM VCLS' 'TM VSCR 1' 'TM VSCR 2' 'TM VSCR 3' 'TM VSCR 4' 'TM VPOL' 'TM VPOL F' > $W/tree/T.BAT
T 'TM REM' 'CLS' 'TM DIR' 'CLS' 'TM -DIR' 'CLS' 'TM TYPE KJ.TXT' 'CLS' 'TM -TYPE KJ.TXT' 'TM VCLS' > $W/tree/TF.BAT
T '@ECHO OFF' 'ECHO == 437 >> RES.TXT' 'FM11MODE 437 EX' 'CALL T' \
  'ECHO == AX EX >> RES.TXT' 'FM11MODE AX EX' 'CALL T' \
  'ECHO == AX BS >> RES.TXT' 'FM11MODE AX BS' 'CALL T' \
  'ECHO == FM EX >> RES.TXT' 'FM11MODE AX FM EX' 'CALL TF' \
  'ECHO == FM BS >> RES.TXT' 'FM11MODE AX FM BS' 'CALL TF' \
  'ECHO == FMGX AX >> RES.TXT' 'FM11MODE AX EX' 'FMGX' 'CALL T' \
  'ECHO == FMGX 437 >> RES.TXT' 'FM11MODE 437 EX' 'CALL T' 'FMGX /U' \
  'FM11MODE AX EX' 'CLS' 'TYPE RES.TXT' > $W/tree/RUN.BAT
cp $FMGX $W/tree/FMGX.COM
for t in tm vscr vcls vpol; do cp $FB/bin/test/$t.COM $W/tree/$(echo $t | tr a-z A-Z).COM; done
$FB/cmds/mkfm11dos build $W/p.img --stage0 $SH/fmboot.bin --msboot ../v4.0/src/BOOT/MSBOOT.BIN --shim $SH/fmbios.bin --sector1024 --tree $W/tree | tail -1
$FB/cmds/mkfm11dos d77 $W/p.img $OUT
rm -rf $W
