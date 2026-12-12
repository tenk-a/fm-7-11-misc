#!/bin/sh
# usage: bld/build.sh [linux|win|test|clean] ...   (default: linux win test)
cd "$(dirname "$0")/.." || exit 1
[ $# -eq 0 ] && set -- linux win test
for t in "$@"; do
	case $t in
	linux)
		cmake -S . -B build/linux -DCMAKE_BUILD_TYPE=Release >/dev/null && cmake --build build/linux -j || exit 1
		;;
	win)
		cmake -S . -B build/win -DCMAKE_BUILD_TYPE=Release -DCMAKE_TOOLCHAIN_FILE=bld/mingw-w64.cmake >/dev/null && cmake --build build/win -j || exit 1
		;;
	test)
		(cd build/linux && ctest --output-on-failure) || exit 1
		;;
	clean)
		rm -rf build bin
		;;
	*)
		echo "unknown target: $t" >&2
		exit 1
		;;
	esac
done
