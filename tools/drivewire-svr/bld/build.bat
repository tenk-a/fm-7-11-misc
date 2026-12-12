@echo off
rem usage: bld\build [test]   (MinGW-w64 g++ and cmake in PATH, e.g. C:\msys64\mingw64\bin)
pushd "%~dp0.."
cmake -S . -B build\mingw -G "MinGW Makefiles" -DCMAKE_BUILD_TYPE=Release >nul || goto END
cmake --build build\mingw -j || goto END
if /i "%1"=="test" (cd build\mingw && ctest --output-on-failure)
:END
popd
