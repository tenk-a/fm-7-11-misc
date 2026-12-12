#!/bin/sh
# allbuild.sh [native]: build the host tools and, with mingw-w64, the Windows exe; then init.sh
cd "$(dirname "$0")" || exit 1
fail=
run() {
    name=$1
    shift
    echo "== $name"
    "$@" || fail="$fail $name"
}
run drivewire-svr sh drivewire-svr/bld/build.sh linux
run imgtod77 make -C imgtod77/bld
run kkdic make -C kkdic/src
run mkdwdisk make -C mkdwdisk/src
run msdosImg2file make -C msdosImg2file/src
run os9img2file make -C os9img2file/src
if [ "$1" != native ]; then
    if command -v x86_64-w64-mingw32-gcc >/dev/null 2>&1; then
        run drivewire-svr.exe sh drivewire-svr/bld/build.sh win
        wcc=x86_64-w64-mingw32-gcc
        run imgtod77.exe $wcc -O2 -static -o imgtod77/bin/imgtod77.exe imgtod77/src/imgtod77.c
        k=kkdic/src
        run mkkkdic.exe $wcc -O2 -static -std=c99 -Wall -Wextra -o kkdic/bin/mkkkdic.exe $k/mkkkdic.c $k/kktab.c $k/kkcode.c
        run kkref.exe $wcc -O2 -static -std=c99 -Wall -Wextra -o kkdic/bin/kkref.exe $k/kkref.c $k/kkeng.c $k/kktab.c $k/kkcode.c
        run tkkref.exe $wcc -O2 -static -std=c99 -Wall -Wextra -DTKK -o kkdic/bin/tkkref.exe $k/kkref.c $k/tkk.c $k/kktab.c $k/kkcode.c
        run kkgen.exe $wcc -O2 -static -std=c99 -Wall -Wextra -o kkdic/bin/kkgen.exe $k/kkgen.c $k/tkk.c $k/kkeng.c $k/kktab.c $k/kkcode.c
        run mkdwdisk.exe $wcc -O2 -static -std=c99 -Wall -o mkdwdisk/bin/mkdwdisk.exe mkdwdisk/src/mkdwdisk.c
        run msdosImg2file.exe make -C msdosImg2file/src win
        run os9img2file.exe make -C os9img2file/src win
    else
        echo "allbuild.sh: no x86_64-w64-mingw32-gcc, Windows exe skipped" >&2
    fi
fi
sh ./init.sh
if [ -n "$fail" ]; then
    echo "allbuild.sh: failed:$fail" >&2
    exit 1
fi
