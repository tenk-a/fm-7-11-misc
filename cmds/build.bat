@echo off
rem build.bat: build the tools, MS-DOS 4.0, VZ Editor, EDR-DOS and the disk images (Windows)
rem   FM711MISC_DOSBOX = dosbox-x.exe (config.bat may set it; else the one in PATH)
rem   INFOZIP = the folder with unzip60 and zip30 (else thirdparty\infozip)
setlocal
if exist "%~dp0config.bat" call "%~dp0config.bat"
pushd "%~dp0.."
call cmds\env.bat
if errorlevel 1 goto fail
for %%C in (git gcc g++ nasm jwasm as63 wmake wcl) do (
    where %%C >nul 2>nul
    if errorlevel 1 (echo build.bat: %%C not found, run setup.bat first& goto fail)
)
if not defined INFOZIP set INFOZIP=%CD%\thirdparty\infozip
if not defined FM711MISC_DOSBOX for /f "delims=" %%P in ('where dosbox-x.exe 2^>nul') do if not defined FM711MISC_DOSBOX set FM711MISC_DOSBOX=%%P
set DB=
if defined FM711MISC_DOSBOX set DB=-DosBox '%FM711MISC_DOSBOX%'
set PS=powershell -NoProfile -ExecutionPolicy Bypass -Command
set M=86\MS-DOS\v4.0-FM11\cmds
if not exist %M%\build.ps1 (echo build.bat: no 86\MS-DOS, run setup.bat first& goto fail)
if not exist 86\edrdos\fm11\cmds\build.bat (echo build.bat: no 86\edrdos, run setup.bat first& goto fail)
if not exist 86\VZEditor\SRC (echo build.bat: no 86\VZEditor, run setup.bat first& goto fail)

echo == tools: mkdwdisk, d77img, msdosImg2file, basicImg2file, os9img2file, drivewire-svr, kkdic, dskimg
for %%T in (mkdwdisk d77img msdosImg2file basicImg2file) do (
    if not exist tools\%%T\bin mkdir tools\%%T\bin
    gcc -std=c99 -O2 -Wall -static -Itools\common\src -o tools\%%T\bin\%%T.exe tools\%%T\src\%%T.c
    if errorlevel 1 goto fail
)
call :os9
if errorlevel 1 goto fail
call :dwsvr
if errorlevel 1 goto fail
call tools\kkdic\bld\build.bat >nul
if errorlevel 1 (echo build.bat: tools\kkdic failed& goto fail)
for %%V in (FM11 PC98 PCAT HOST) do (
    call tools\dskimg\bld\build.bat %%V
    for %%F in (dskimg_r dskimg_w dskcpy dskfmt) do if not exist tools\dskimg\bin\%%V\%%F.exe (echo build.bat: no %%V\%%F.exe& goto fail)
)
for %%F in (format sys) do if not exist tools\dskimg\bin\FM11\%%F.exe (echo build.bat: no %%F.exe& goto fail)
call tools\init.bat >nul
if not exist cmds\mkdwdisk.exe (echo build.bat: no cmds\mkdwdisk.exe& goto fail)

echo == 86\fm11bios
call 86\fm11bios\bld\build.bat
if errorlevel 1 goto fail
echo == machine\fm-11\romsave
call machine\fm-11\romsave\bld\build_dos.bat
if errorlevel 1 goto fail
echo == 86\infozip
call 86\infozip\bld\build.bat
if errorlevel 1 goto fail
echo == 86\kkfep
call 86\kkfep\bld\build.bat
if errorlevel 1 goto fail

echo == MS-DOS 4.0
%PS% "& '%M%\build.ps1' -Dir MESSAGES,MAPPER,BOOT,BIOS,DOS,CMD %DB%"
for %%F in (BIOS\IO.SYS DOS\MSDOS.SYS CMD\COMMAND\COMMAND.COM BOOT\MSBOOT.BIN CMD\MEM\MEM.EXE) do if not exist 86\MS-DOS\v4.0\src\%%F (echo build.bat: no %%F& goto faildb)

echo == MS-DOS 4.0: MSDOS.SYS and COMMAND.COM for Shift-JIS
%PS% "& '%M%\build-kj.ps1' %DB%"
if errorlevel 1 goto faildb

echo == MS-DOS 4.0: IO.SYS that can move the DOS to the top of the RAM
%PS% "& '%M%\build-hi.ps1' %DB%"
if errorlevel 1 goto faildb

echo == VZ Editor
for %%H in (US IBMJ IBMAX TOOLS) do %PS% "& '86\VZ-Misc\bld\build.ps1' -Hard %%H %DB%"
for %%F in (VZUS.COM VZIBMJ.COM VZIBMAX.COM VMAP.COM ZCOPY.COM) do if not exist 86\VZ-Misc\bin\%%F (echo build.bat: no %%F& goto faildb)

echo == MS-DOS 4.0: disk images
%PS% "& '%M%\mkdisks.ps1' -NoBios"
if errorlevel 1 goto fail
echo == EDR-DOS and its disk images
call 86\edrdos\fm11\cmds\build.bat -NoBios
if errorlevel 1 goto fail

popd
echo build.bat: done
exit /b 0
:faildb
echo build.bat: DOSBox-X: set FM711MISC_DOSBOX to dosbox-x.exe
:fail
popd
echo build.bat: failed
exit /b 1
:os9
set O=tools\os9img2file
if not exist %O%\bin mkdir %O%\bin
if not exist %O%\build\inc\os9 mkdir %O%\build\inc\os9
if not exist %O%\build\inc\common mkdir %O%\build\inc\common
copy /y tools\common\src\zipmem.h %O%\build\inc\common\zipmem.h >nul
gcc -O2 -static -std=gnu99 -w -DJAPANESE -I%O%\build\inc\os9 -o %O%\bin\os9img2file.exe %O%\src\os9img2file.c
exit /b %errorlevel%
:dwsvr
if not exist tools\drivewire-svr\bin mkdir tools\drivewire-svr\bin
pushd tools\drivewire-svr\src
g++ -std=c++20 -O2 -Wall -Wextra -static -o ..\bin\drivewire-svr.exe main.cpp dw_server.cpp dw_disk.cpp dw_vser.cpp log.cpp opts.cpp serial.cpp sock.cpp tcp.cpp -lws2_32
set E=%errorlevel%
popd
exit /b %E%
