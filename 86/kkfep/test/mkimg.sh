#!/bin/sh
# mkimg.sh: FM-11 MS-DOS boot image (unified-256, AX) with KKFEP.SYS -> ../build/kkfep.2hd  (WSL)
#   DIC=path (default A:\KKDIC.DIC)  NODIC=1 (no dictionary on A:)  OPT="/ON ..."  MORE="files..."  CFG="XT AX"  COM=1 (INSTALL=KKFEP.COM)  NOFEP=1 (run KKFEP by hand)
set -e
K=$(cd "$(dirname "$0")/.." && pwd)
M=$K/../MS-DOS/v4.0-FM11
S=$M/../v4.0/src
T=$K/build/img
mkdir -p $T
make -C $K/src > /dev/null
L="DEVICE=KKFEP.SYS"
[ -n "$COM" ] && L="INSTALL=KKFEP.COM"
L="$L ${DIC:-A:\\KKDIC.DIC} $OPT"
[ -n "$NOFEP" ] && L="REM"
printf 'REM FM11=%s\r\n%s\r\nDEVICE=FMNLS.SYS\r\n' "${CFG:-XT AX}" "$L" > $T/CONFIG.SYS
D="$K/bin/KKDIC.DIC $K/bin/KKDIC.TXT"
[ -n "$NODIC" ] && D=
$M/../../fm11bios/cmds/mkfm11dos build $K/build/kkfep.2hd --stage0 $M/bin/unified-256/fmboot.bin \
    --msboot $S/BOOT/MSBOOT.BIN --shim $M/bin/unified-256/fmbios.bin \
    $M/bin/msdos-high/IO.SYS $M/bin/msdos-kanji/MSDOS.SYS $M/bin/msdos-kanji/COMMAND.COM $T/CONFIG.SYS \
    $M/bin/fm11/FM11MODE.COM $M/bin/fm11/FMNLS.SYS $K/bin/KKFEP.SYS $K/bin/KKFEP.COM $D $MORE 2>&1 | tail -1
