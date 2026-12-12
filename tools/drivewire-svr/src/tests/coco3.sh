#!/bin/sh
# coco3.sh [SCENARIO]: MAME coco3 (Becker port, NitrOS-9 EOU) on bin/drivewire-svr
EOU=${EOU:-build/coco3}
MAME=${MAME:-mame}
E=${E:-6896}
S=${1:-coco3_net}
cd "$(dirname "$0")/../.." || exit 1
D=$(pwd)
case $EOU in /*) ;; *) EOU=$D/$EOU ;; esac
[ -f "$EOU/68MESSRGB_RTC.VHD" ] || { echo "coco3.sh: no $EOU/68MESSRGB_RTC.VHD" >&2; exit 1; }
OUT=$D/build/$S
rm -rf "$OUT"
mkdir -p "$OUT" "$EOU/cfg"
cat > "$EOU/cfg/coco3.cfg" <<EOF
<?xml version="1.0"?>
<mameconfig version="10">
    <system name="coco3">
        <input>
            <port tag=":beckerport" type="CONFIG" mask="1" defvalue="0" value="1" />
        </input>
    </system>
</mameconfig>
EOF
cd "$OUT" || exit 1
dd if=/dev/zero of=x0.dsk bs=256 count=630 2>/dev/null
"$D/bin/drivewire-svr" ${DWV:--v} -p 65504 -0 x0.dsk > dw.log 2>&1 &
DWPID=$!
"$D/bin/dwtest" --echo $E > echo.log 2>&1 &
EPID=$!
echo $EPID > echo.pid
sleep 1
SCEN=${SCDIR:-$D/src/tests}/$S.txt OUT=$OUT BIN=$D/bin E=$E SDL_VIDEODRIVER=${SDL_VIDEODRIVER:-dummy} timeout "${MAME_TIMEOUT:-900}" "$MAME" coco3 -rompath "$EOU/roms" \
	-cfg_directory "$EOU/cfg" -nvram_directory "$EOU/nvram" -snapshot_directory "$OUT" \
	-ext fdc,bios=rgbdos -hard1 "$EOU/68MESSRGB_RTC.VHD" -window -nomaximize -resolution 640x480 -video none -sound none -skip_gameinfo \
	-autoboot_script "$D/src/tests/coco3.lua" > mame.log 2>&1
kill $DWPID $(cat echo.pid) 2>/dev/null
wait $DWPID 2>/dev/null
grep -v '^drivewire-svr:' dw.log | sort | uniq -c | sort -rn | head -20
ls "$OUT"/*.png
