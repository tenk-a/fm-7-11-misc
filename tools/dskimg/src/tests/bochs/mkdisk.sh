#!/bin/sh
# mkdisk.sh WORK BIN FDBOOT: boot.img (FreeDOS) and hd.img (C:) for run.sh
# runs as root in WSL or Linux (loop mounts)
set -e
work=$1 bin=$2 fdboot=$3
cd "$work"
mnt=$(mktemp -d)
trap 'umount "$mnt" 2>/dev/null || true; rmdir "$mnt"' EXIT

cp "$fdboot" boot.img
mount -o loop boot.img "$mnt"
rm -rf "$mnt/FREEDOS/SETUP" "$mnt/SETUP.BAT"
printf '%s\r\n' 'FILES=30' 'BUFFERS=20' 'LASTDRIVE=Z' \
    'SHELL=A:\COMMAND.COM A:\ /E:1024 /P:A:\FDAUTO.BAT' > "$mnt/FDCONFIG.SYS"
printf '%s\r\n' '@ECHO OFF' 'PATH A:\FREEDOS\BIN;C:\' 'C:' 'CTTY COM1' \
    'CALL C:\RUN.BAT' 'ECHO END OF RUN' 'CTTY CON' \
    'A:\FREEDOS\BIN\FDAPM POWEROFF' > "$mnt/FDAUTO.BAT"
umount "$mnt"

rm -f hd.img
dd if=/dev/zero of=hd.img bs=516096 count=64 2>/dev/null
echo '63,64449,6,*' | sfdisk -q hd.img >/dev/null 2>&1
put() { dd of=hd.img bs=1 seek="$1" conv=notrunc 2>/dev/null; }
printf '\353\074\220MSDOS5.0\000\002\004\001\000\002\000\002\301\373\370\100\000\077\000\020\000\077\000\000\000\000\000\000\000\200\000\051\001\002\003\004DSKTEST    FAT16   ' | put 32256
printf '\125\252' | put 32766
printf '\370\377\377\377' | put 32768
printf '\370\377\377\377' | put 65536
mount -o loop,offset=32256 hd.img "$mnt"
for p in dskimg_r dskimg_w dskcpy dskfmt; do cp "$bin/$p.exe" "$mnt/"; done
cp src.img "$mnt/S.IMG"
cp run.bat "$mnt/RUN.BAT"
umount "$mnt"
