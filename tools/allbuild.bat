@echo off
rem allbuild.bat: build the Windows host tools (MinGW-w64 gcc, cmake), Linux ones in WSL, collect
setlocal
cd /d "%~dp0"
where gcc >nul 2>nul || set "PATH=C:\msys64\mingw64\bin;%PATH%"
set FAIL=
set CC=gcc -O2 -static

echo == basicImg2file
if not exist basicImg2file\bin mkdir basicImg2file\bin
%CC% -std=c99 -Wall -Wextra -Icommon\src -o basicImg2file\bin\basicImg2file.exe basicImg2file\src\basicImg2file.c || set FAIL=%FAIL% basicImg2file

echo == dskcnv
call dskcnv\src\mk.bat || set FAIL=%FAIL% dskcnv

echo == drivewire-svr
cmake -S drivewire-svr -B drivewire-svr\build\mingw -G "MinGW Makefiles" -DCMAKE_BUILD_TYPE=Release >nul && cmake --build drivewire-svr\build\mingw -j || set FAIL=%FAIL% drivewire-svr

echo == d77img
if not exist d77img\bin mkdir d77img\bin
%CC% -o d77img\bin\d77img.exe d77img\src\d77img.c || set FAIL=%FAIL% d77img

echo == kkdic
if not exist kkdic\bin mkdir kkdic\bin
%CC% -std=c99 -Wall -Wextra -o kkdic\bin\mkkkdic.exe kkdic\src\mkkkdic.c kkdic\src\kktab.c kkdic\src\kkcode.c || set FAIL=%FAIL% mkkkdic
%CC% -std=c99 -Wall -Wextra -o kkdic\bin\kkref.exe kkdic\src\kkref.c kkdic\src\kkeng.c kkdic\src\kktab.c kkdic\src\kkcode.c || set FAIL=%FAIL% kkref
%CC% -std=c99 -Wall -Wextra -o kkdic\bin\kkgen.exe kkdic\src\kkgen.c kkdic\src\tkk.c kkdic\src\kkeng.c kkdic\src\kktab.c kkdic\src\kkcode.c || set FAIL=%FAIL% kkgen

echo == mkdwdisk
if not exist mkdwdisk\bin mkdir mkdwdisk\bin
%CC% -std=c99 -Wall -o mkdwdisk\bin\mkdwdisk.exe mkdwdisk\src\mkdwdisk.c || set FAIL=%FAIL% mkdwdisk

echo == msdosImg2file
if not exist msdosImg2file\bin mkdir msdosImg2file\bin
%CC% -std=c99 -Wall -Wextra -Icommon\src -o msdosImg2file\bin\msdosImg2file.exe msdosImg2file\src\msdosImg2file.c || set FAIL=%FAIL% msdosImg2file

echo == os9img2file
if not exist os9img2file\bin mkdir os9img2file\bin
if not exist os9img2file\build\inc\os9 mkdir os9img2file\build\inc\os9
if not exist os9img2file\build\inc\common mkdir os9img2file\build\inc\common
copy /y common\src\zipmem.h os9img2file\build\inc\common\zipmem.h >nul
copy /y common\src\sjisname.h os9img2file\build\inc\common\sjisname.h >nul
%CC% -std=gnu99 -w -DJAPANESE -Ios9img2file\build\inc\os9 -o os9img2file\bin\os9img2file.exe os9img2file\src\os9img2file.c || set FAIL=%FAIL% os9img2file

where wcl386 >nul 2>nul && (echo == dskimg HOST& call dskimg\bld\build.bat HOST)

where wsl >nul 2>nul && (echo == WSL& wsl -e sh ./allbuild.sh native || set FAIL=%FAIL% WSL)
where wsl >nul 2>nul || call "%~dp0init.bat"
if not "%FAIL%"=="" (echo allbuild.bat: failed:%FAIL%& exit /b 1)
