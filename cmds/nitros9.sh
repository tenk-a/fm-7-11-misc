#!/bin/sh
# nitros9.sh [setup|build|nitrosix9|dist|package|package:NAME]...: NitrOS-9 and nitrosix9 for the FM-7 / FM77AV / FM-11 / MB-S1 / BML3 (Linux / WSL)
# FM711MISC_PACKAGE = the folder for the *.7z (else package/ of ../fm-7-11-misc, else package/)
set -e
R=${RETROROOT:-$(cd "$(dirname "$0")/.." && pwd)}
W=${RETROWSL:-$HOME/proj/$(basename "$R")}
export RETROROOT="$R"
if [ -z "$NITROS9" ]; then
    NITROS9=$W/09/NitrOS9
    [ -d "$NITROS9/defs" ] || NITROS9=$R/09/NitrOS9
fi
NITROS9_URL=${NITROS9_URL:-https://github.com/tenk-a/nitros9.git}
NITROS9_BRANCH=${NITROS9_BRANCH:-fm711l3s1}
CANNA_URL=${CANNA_URL:-https://github.com/canna-input/canna.git}
AS63_URL=${AS63_URL:-https://github.com/tenk-a/as63.git}
AS63=$R/thirdparty/bin/as63
OUT=$FM711MISC_PACKAGE
[ -n "$OUT" ] || [ ! -d "$R/../fm-7-11-misc/cmds" ] || OUT=$(cd "$R/../fm-7-11-misc" && pwd)/package
OUT=${OUT:-$R/package}

die() { echo "nitros9.sh: $*" >&2; exit 1; }

need() {
    for c in git make cc iconv lwasm os9; do
        command -v $c > /dev/null || die "no $c (doc/build_nitros9.md)"
    done
}

setup() {
    need
    [ -d "$NITROS9/defs" ] || git clone -b "$NITROS9_BRANCH" "$NITROS9_URL" "$NITROS9"
    [ -d "$R/tools/kkdic/thirdparty/canna/dic" ] ||
        git clone --depth 1 -b release-3.7p3 "$CANNA_URL" "$R/tools/kkdic/thirdparty/canna"
    [ -d "$R/thirdparty/as63/src" ] || git clone "$AS63_URL" "$R/thirdparty/as63"
    if [ ! -x "$AS63" ]; then
        mkdir -p "$R/thirdparty/bin"
        (cd "$R/thirdparty/as63/src" && cc -DNDEBUG -O2 -o "$AS63" as63.c gencode.c macro.c optab.c objout.c)
    fi
}

build() {
    need
    [ -d "$NITROS9/defs" ] || die "no $NITROS9 (nitros9.sh setup)"
    [ -x "$AS63" ] || die "no $AS63 (nitros9.sh setup)"
    make -C "$R/tools/dskcnv/src"
    make -C "$R/tools/kkdic/src" all dic
    mkdir -p "$R/cmds"
    cp "$R/tools/dskcnv/bin/dskcnv" "$R/cmds/"
    make -C "$R/09/kkfep/src" NOS9="$NITROS9" AS63SRC="$R/thirdparty/as63/src"
    make -C "$R/09/nitros9prog" NITROS9="$NITROS9" AS63="$AS63"
    AS=$AS63 sh "$R/machine/mb-s1/altrom/src/build.sh"
    sh "$NITROS9/recipes/fmdist/mkall.sh" $NAMES
}

nitrosix9() {
    need
    make -C "$R/09/nitrosix9/bld" NITROS9="$NITROS9" AS63="$AS63" AS63SRC="$R/thirdparty/as63/src" \
        KKDIC="$R/tools/kkdic/bin"
}

dist() {
    n=0
    for f in "$NITROS9"/diskimage/ni*.d77 "$NITROS9"/diskimage/ni*.dsk "$NITROS9"/diskimage/ni*_hdd.img "$R"/09/nitrosix9/bin/nx*.d77; do
        [ -f "$f" ] || continue
        b=$(basename "$f")
        case $b in
        ni10*|ni11*|nx11*) m=fm11ad l=l2 ;;
        ni77*) m=fm7 l=l1 ;;
        ni7a*|ni20*|ni40*|ni4e*|nx20*) m=fm7 l=l2 ;;
        nil3*|nis1*) m=mb-s1 l=l1 ;;
        nxs1*) m=mb-s1 l=l2 ;;
        *) continue ;;
        esac
        t=$(echo "$b" | sed -E "s/^(ni..)base/\1${l}bt/; s/^(ni..)mix/\1${l}mx/")
        case $t in
        ni20l2mx.dsk) t=ni20l2mx_dw.img ;;
        nis1l1mx.dsk) t=nis1l1mx_dw.img ;;
        esac
        mkdir -p "$R/dist/$m"
        cp -p "$f" "$R/dist/$m/$t"
        echo "dist/$m/$t"
        n=$((n + 1))
    done
    [ $n -gt 0 ] || die "no images in $NITROS9/diskimage (nitros9.sh build)"
}

make7z() {
    if command -v bsdtar > /dev/null; then
        bsdtar -a -c -f "$1" *
    elif command -v 7z > /dev/null; then
        7z a -bd "$1" * > /dev/null
    elif [ -x /mnt/c/Windows/System32/tar.exe ]; then
        /mnt/c/Windows/System32/tar.exe -a -c -f "$(wslpath -w "$(dirname "$1")")\\$(basename "$1")" *
    else
        die "no bsdtar and no 7z"
    fi
}

# pack NAME FOLDER README DOC... -- IMAGE...: dist/FOLDER/IMAGE and the documents -> NAME.7z
pack() {
    p=$1 d=$2 m=$3
    [ -z "$ONLY" ] || [ "$ONLY" = "$p" ] || return 0
    shift 3
    s=$R/build/package/$p
    rm -rf "$s"
    mkdir -p "$s/doc" "$OUT"
    cp "$R/$m" "$s/README.md"
    cp "$R/09/nitros9prog/LICENSE" "$s/LICENSE"
    cp "$R/09/nitrosix9/README.md" "$s/nitrosix9.md"
    cp "$R/09/nitrosix9/doc/usage.md" "$s/doc/usage.md"
    while [ "$1" != -- ]; do
        cp "$R/09/nitros9prog/$1/README.md" "$s/$1.md"
        shift
    done
    shift
    for f in "$@"; do cp -p "$R/dist/$d/$f" "$s/"; done
    if [ $d = mb-s1 ]; then
        mkdir "$s/altrom"
        cp "$R"/machine/mb-s1/altrom/bin/*.ROM "$R/machine/mb-s1/altrom/LICENSE" "$s/altrom/"
        cp "$R/machine/mb-s1/altrom/README.md" "$s/altrom/README.md"
    fi
    rm -f "$OUT/$p.7z"
    (cd "$s" && make7z "$OUT/$p.7z")
    echo "$OUT/$p.7z"
}

package() {
    pack fm7-nitros9 fm7 doc/package/fm7-nitros9.md unixtools -- ni77l1bt.d77 ni77l1bk.d77 ni7al2bt.d77 \
        ni20l2bt.d77 ni20l2mx.d77 ni20l2mx_dw.img ni40l2mx.d77 ni4el2mx.d77 nx20mix.d77
    pack fm11ad-nitros9 fm11ad doc/package/fm11ad-nitros9.md unixtools -- ni10l2bt.d77 ni11l2bt.d77 ni11l2mx.d77 \
        ni11l2_hdd.img ni10l1bt.d77 ni11l1bt.d77 ni10n2bt.d77 ni11n2bt.d77 ni11n2mx.d77 nx11mix.d77
    pack mb-s1-nitros9 mb-s1 doc/package/mb-s1-nitros9.md unixtools -- nil3l1bt.d77 nis1l1bt.d77 nis1l1mx.d77 \
        nis1l1mx_dw.img nxs1mix.d77
}

[ $# -gt 0 ] || set -- setup build nitrosix9 dist
for step in "$@"; do
    case $step in
    setup|build|nitrosix9|dist) $step ;;
    package) ONLY= ; package ;;
    package:*) ONLY=${step#package:}; package ;;
    *) die "usage: nitros9.sh [setup|build|nitrosix9|dist|package|package:NAME]..." ;;
    esac
done
