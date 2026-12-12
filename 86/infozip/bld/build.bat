@echo off
rem build.bat: 16-bit DOS UNZIP.EXE and ZIP.EXE from the Info-ZIP sources with Open Watcom on Windows (wcc in PATH)
rem   INFOZIP = the folder with unzip60 and zip30
setlocal
if not defined INFOZIP (echo build.bat: set INFOZIP to the folder with unzip60 and zip30& exit /b 1)
if not exist "%INFOZIP%\unzip60\unzip.c" (echo build.bat: no unzip60 in %INFOZIP%& exit /b 1)
for %%I in ("%~dp0..") do set P=%%~fI
set B=%P%\build
if not exist "%B%\u" mkdir "%B%\u"
if not exist "%B%\z" mkdir "%B%\z"
if not exist "%P%\bin" mkdir "%P%\bin"
set OPT=-bt=DOS -ml -0 -zt -zq -s -oehiklrt

pushd "%INFOZIP%\unzip60"
set CF=%OPT% -DMSDOS -DASM_CRC
set O=
for %%N in (unzip crc32 crypt envargs explode extract fileio globals inflate list match process ttyio unreduce unshrink zipinfo) do (
    wcc %CF% -fo="%B%\u\%%N.obj" %%N.c || goto fail
    call set O=%%O%%,%B%\u\%%N.obj
)
wcc %CF% -fo="%B%\u\msdos.obj" msdos\msdos.c || goto fail
wasm -bt=DOS -ml -0 -zq -fo="%B%\u\crc_i86.obj" msdos\crc_i86.asm || goto fail
wlink option quiet system dos option el option map=%B%\unzip.map name %P%\bin\UNZIP.EXE file %O:~1%,%B%\u\msdos.obj,%B%\u\crc_i86.obj || goto fail
popd

pushd "%INFOZIP%\zip30"
set CF=%OPT% -DDOS -DMEDIUM_MEM -DDYN_ALLOC -DASM_CRC -DASMV
set AF=-bt=DOS -ml -0 -zq -DMEDIUM_MEM -DDYN_ALLOC
set O=
for %%N in (zip crypt ttyio zipfile zipup util fileio deflate trees globals crc32) do (
    wcc %CF% -fo="%B%\z\%%N.obj" %%N.c || goto fail
    call set O=%%O%%,%B%\z\%%N.obj
)
wcc %CF% -fo="%B%\z\msdos.obj" msdos\msdos.c || goto fail
wasm %AF% -fo="%B%\z\crc_i86.obj" msdos\crc_i86.asm || goto fail
wasm %AF% -fo="%B%\z\match.obj" msdos\match.asm || goto fail
wlink option quiet system dos option el option map=%B%\zip.map name %P%\bin\ZIP.EXE file %O:~1%,%B%\z\msdos.obj,%B%\z\crc_i86.obj,%B%\z\match.obj || goto fail
popd
copy /y "%INFOZIP%\unzip60\LICENSE" "%P%\bin\UNZIP.LIC" >nul
copy /y "%INFOZIP%\zip30\LICENSE" "%P%\bin\ZIP.LIC" >nul
dir /b "%P%\bin"
exit /b 0
:fail
popd
echo build.bat: failed
exit /b 1
