#!/bin/sh
# dosv.sh: KKFEP.COM on the DOS/V of DOSBox-X (dosv=jp), keys through KKAT.COM -> ../build/dosv/KKAT.TXT  (WSL)
#   KEYS=kanjihenkan_ (_ = SPACE)  OPT="/ON ..."  DIC=KKDIC.DIC  EMS=true
set -e
K=$(cd "$(dirname "$0")/.." && pwd)
W=$K/build/dosv
mkdir -p $W
make -C $K/src > /dev/null
nasm -f bin -o $W/KKAT.COM $K/test/kkat.asm
cp $K/bin/KKFEP.COM $W/
cp $K/bin/${DIC:-KKDIC.DIC} $W/KKDIC.DIC
rm -f $W/KKAT.TXT $W/FEP.TXT
(cd $W && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout -s KILL 120 dosbox-x -silent -fastlaunch \
    -set "cpu cycles=max" -set "dosv dosv=jp" -set "dos ems=${EMS:-false}" \
    -c "mount c ." -c "c:" -c "KKFEP ${OPT:-/ON} > FEP.TXT" -c "KKAT ${KEYS:-kanjihenkan_}" > ../dosv.log 2>&1) || true
tr -d '\r' < $W/FEP.TXT
iconv -f CP932 -t UTF-8 $W/KKAT.TXT
