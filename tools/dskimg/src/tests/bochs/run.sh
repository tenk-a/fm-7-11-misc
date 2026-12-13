#!/bin/sh
# run.sh [1440|720|1200|wp|names ...]: tests the PCAT version in Bochs, no window
# Git Bash + WSL. FDBOOT: FreeDOS 1.3 boot floppy image, BOCHS: Bochs folder
set -e
cd "$(dirname "$0")"
here=$(pwd)
root=$(cd ../../../../.. && pwd)
work=$root/tools/dskimg/build/bochs
BOCHS=${BOCHS:-"/c/Program Files/Bochs-3.0"}
[ -f "$FDBOOT" ] || { echo "set FDBOOT to a FreeDOS 1.3 boot floppy image (FD13BOOT.img)"; exit 1; }
[ -f "$BOCHS/bochs.exe" ] || { echo "set BOCHS to the folder of bochs.exe"; exit 1; }
[ -f "$root/tools/dskimg/bin/PCAT/dskfmt.exe" ] || { echo "build the PCAT version first"; exit 1; }
mkdir -p "$work"
[ $# -gt 0 ] || set -- 1440 720 wp names
bad=0

wsl_path() { (cd "$(dirname "$1")" && printf '/mnt%s/%s' "$(pwd)" "$(basename "$1")"); }
ng() { echo "  NG: $*"; bad=1; ok=0; }
same() { cmp -s "$1" "$2" || ng "$3"; }
rcs() { n=$(tr -d '\r' <com1.txt | grep -c '^RC1' || true); [ "$n" = "$1" ] || ng "$n errors, expected $1"; }
says() { grep -q "$1" com1.txt || ng "no message: $1"; }
bat() { printf '%s\r\n' "$@" > run.bat; }

# boot TYPE MEDIA WP SECONDS
boot() {
    cat > bochsrc.txt <<RC
config_interface: textconfig
display_library: nogui
memory: guest=16, host=16
romimage: file="$(cygpath -w "$BOCHS/BIOS-bochs-latest")"
vgaromimage: file="$(cygpath -w "$BOCHS/VGABIOS-lgpl-latest.bin")"
boot: floppy
floppya: type=1_44, 1_44="boot.img", status=inserted
floppyb: type=$1, $2="b.img", status=inserted, write_protected=$3
ata0: enabled=1, ioaddr1=0x1f0, ioaddr2=0x3f0, irq=14
ata0-master: type=disk, path="hd.img", mode=flat, cylinders=64, heads=16, spt=63
cpu: count=1, ips=50000000
clock: sync=none
com1: enabled=1, mode=file, dev="com1.txt"
log: bochs.log
panic: action=fatal
error: action=report
info: action=report
debug: action=ignore
mouse: enabled=0
RC
    MSYS_NO_PATHCONV=1 wsl -u root -e sh "$(wsl_path "$here/mkdisk.sh")" "$(wsl_path "$work/.")" \
        "$(wsl_path "$root/tools/dskimg/bin/PCAT")" "$(wsl_path "$FDBOOT")"
    rm -rf com1.txt bochs.log ./*.lock c
    timeout "$4" "$BOCHS/bochs.exe" -q -f bochsrc.txt </dev/null >out.txt 2>&1 || true
    says 'END OF RUN'
    "$root/cmds/msdosImg2file.exe" get -q -p1 -dc hd.img >/dev/null || ng "cannot read hd.img"
}

# rw FORMAT BYTES TYPE MEDIA SECONDS
rw() {
    head -c "$2" /dev/urandom > src.img
    head -c "$2" /dev/urandom > b.img
    cp b.img b0.img
    bat 'DSKIMG_R B: C:\O1.IMG' 'IF ERRORLEVEL 1 ECHO RC1' \
        'DSKIMG_W C:\S.IMG B:' 'IF ERRORLEVEL 1 ECHO RC1' \
        'DSKIMG_R B: C:\O2.IMG' 'IF ERRORLEVEL 1 ECHO RC1' \
        "DSKFMT -f$1 B:" 'IF ERRORLEVEL 1 ECHO RC1' 'DIR B:'
    boot "$3" "$4" 0 "$5"
    rcs 0
    same c/O1.IMG b0.img "dskimg_r"
    same c/O2.IMG src.img "dskimg_w"
    says 'file system: FAT12'
    says 'File not found'
}

cd "$work"
for t in "$@"; do
    echo "== $t"
    ok=1
    case $t in
    1440) rw 2hd 1474560 1_44 1_44 300 ;;
    720)  rw 2dd 737280 1_44 720k 300 ;;
    1200) rw 2hc 1228800 1_2 1_2 3000 ;;
    wp)
        head -c 1474560 /dev/urandom > src.img
        cp src.img b.img
        bat 'DSKIMG_W C:\S.IMG B:' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKCPY A: B:' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKFMT -f2hd B:' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKIMG_R B: C:\O1.IMG' 'IF ERRORLEVEL 1 ECHO RC1'
        boot 1_44 1_44 1 300
        rcs 3
        says 'write protected'
        same b.img src.img "the disk changed"
        same c/O1.IMG src.img "dskimg_r" ;;
    names)
        head -c 1474560 /dev/urandom > src.img
        cp src.img b.img
        bat 'DSKCPY B: C:\O3.IMG' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKCPY C:\S.IMG B:' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKFMT -f2hd C:' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKIMG_W C:\S.IMG C:' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKIMG_R C:\S.IMG C:\X.IMG' 'IF ERRORLEVEL 1 ECHO RC1' \
            'DSKCPY A: B:' 'IF ERRORLEVEL 1 ECHO RC1'
        boot 1_44 1_44 0 300
        rcs 5
        says 'is not a floppy disk drive'
        same b.img boot.img "dskcpy A: B:" ;;
    *) echo "unknown test: $t"; exit 1 ;;
    esac
    [ $ok = 0 ] || echo "  ok"
    [ $ok = 1 ] || cp com1.txt "ng_$t.txt"
done
[ $bad = 0 ] && echo "all ok" || { echo "NG (the screen text: build/bochs/ng_*.txt)"; exit 1; }
