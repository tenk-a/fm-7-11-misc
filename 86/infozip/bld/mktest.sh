#!/bin/sh
# mktest.sh: FM-11 2HD MS-DOS 4.0 test disk with UNZIP.EXE ZIP.EXE (WSL)
set -e
P=$(cd "$(dirname "$0")/.." && pwd)
RP=$(cd "$P/../.." && pwd)
FB=$RP/86/fm11bios
MK=$FB/cmds/mkfm11dos
SH=$FB/bin/unified
MD=$RP/86/MS-DOS/v4.0-FM11/bin/image/md11xtdv
MB=$RP/86/MS-DOS/v4.0/src/BOOT/MSBOOT.BIN
W=$P/build/test
rm -rf "$W/t"
mkdir -p "$W/t"
for f in IO.SYS MSDOS.SYS COMMAND.COM FC.EXE; do cp "$MD/$f" "$W/t/"; done
cp "$P/bin/UNZIP.EXE" "$P/bin/ZIP.EXE" "$W/t/"
[ -z "$1" ] || cp "$1" "$W/t/H.ZIP"
cp "$MD/LICENSE" "$W/t/LICENSE.TXT"
printf '@ECHO OFF\r\nPATH A:\\\r\nSET TZ=JST-9\r\n' > "$W/t/AUTOEXEC.BAT"
printf 'REM FM11=XT AX\r\nFILES=20\r\n' > "$W/t/CONFIG.SYS"
printf '@ECHO OFF\r\nUNZIP -t H.ZIP\r\nMD D\r\nCOPY FC.EXE D > NUL\r\nCOPY LICENSE.TXT D > NUL\r\nZIP -r D.ZIP D\r\nUNZIP -v D.ZIP\r\n' > "$W/t/T1.BAT"
printf '@ECHO OFF\r\nMD X\r\nCD X\r\nUNZIP \\D.ZIP\r\nCD \\\r\nFC /B FC.EXE X\\D\\FC.EXE\r\nFC /B LICENSE.TXT X\\D\\LICENSE.TXT\r\n' > "$W/t/T2.BAT"
$MK build "$W/t.img" --stage0 "$SH/fmboot.bin" --shim "$SH/fmbios.bin" --sector1024 --msboot "$MB" --tree "$W/t" | tail -1
$MK d77 "$W/t.img" "$W/izt.d77" > /dev/null
ls -l "$W/izt.d77"
