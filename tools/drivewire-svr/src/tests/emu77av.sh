#!/bin/sh
# emu77av.sh [SCENARIO]: 77AVEMU (FM77AV40, NitrOS-9 l2dw_2dd) on bin/drivewire-svr over tcp
RR=${RETROROOT:-$(cd "$(dirname "$0")/../../../.." && pwd)}
W=${RETROWSL:-$HOME/proj/$(basename "$RR")}
N9=${N9:-$W/09/NitrOS9}
MUTSU=${MUTSU:-$W/09/flex/tools/77avemu-dw-build/main_cui/Mutsu_CUI}
FM7ROM=${FM7ROM:-/mnt/c/emu/fm/xm7v3/rom40}
P=${P:-6895}
E=${E:-6896}
S=${1:-emu77av}
R=$N9/recipes/fm7av/l2dw_2dd
cd "$(dirname "$0")/../.." || exit 1
D=$(pwd)
OUT=$D/build/$S
rm -rf "$OUT"
mkdir -p "$OUT"
cp "$R/fs.dsk" "$OUT/x0.dsk"
cd "$OUT" || exit 1
"$D/bin/drivewire-svr" -v -p $P -0 x0.dsk > dw.log 2>&1 &
DWPID=$!
"$D/bin/dwtest" --echo $E > echo.log 2>&1 &
EPID=$!
cd "$D" || exit 1
sleep 1
OUT=$OUT MUTSU=$MUTSU FM7ROM=$FM7ROM MACHINE="-FM77AV40 -COM0SOCK 127.0.0.1 $P" MUTSU_TIMEOUT=900 \
	sh "$N9/level1/fm7/scripts/mutsu.sh" "$D/src/tests/$S.txt" "$R/l2_fm7av_dw_2dd.d77"
kill $DWPID $EPID
wait $DWPID $EPID 2>/dev/null
grep -v '^drivewire-svr:' "$OUT/dw.log" | sort | uniq -c | sort -rn | head -20
ls "$OUT"/*.png
