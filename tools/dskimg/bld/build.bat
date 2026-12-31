@echo off
rem usage: bld\build[PC98|PCAT|FM11|HOST]   (Open Watcom: set up with owsetenv.bat first)
set T=%1
if "%T%"=="" set T=PC98
pushd "%~dp0.."
mkdir build 2>nul
mkdir build\%T% 2>nul
cd src
if "%T%"=="PC98" goto DOS
if "%T%"=="PCAT" goto DOS
if "%T%"=="FM11" goto DOS
mkdir ..\bin\HOST 2>nul
set CC=wcl386 -q -bt=nt -za99 -wx -ox
if defined WATCOM set CC=%CC% -i="%WATCOM%\h\nt"
set HW=hw_host.c
set OUT=..\bin\HOST
goto BUILD
:DOS
mkdir ..\bin\%T% 2>nul
set HW=hw_pc98.c
if "%T%"=="PCAT" set HW=hw_pcat.c
if "%T%"=="FM11" set HW=hw_fm11.c
set CC=wcl -q -bt=dos -ms -za99 -wx -ox -k4096 -D%T%
set OUT=..\bin\%T%
:BUILD
%CC% -fe=%OUT%\dskimg_r.exe dskimg_r.c dskcore.c track.c deflate.c zipfile.c %HW% -fo=..\build\%T%\
%CC% -fe=%OUT%\dskimg_w.exe dskimg_w.c dskcore.c track.c inflate.c zipfile.c %HW% -fo=..\build\%T%\
%CC% -fe=%OUT%\dskcpy.exe dskcpy.c dskcore.c track.c %HW% -fo=..\build\%T%\
set SYSC=
if "%T%"=="FM11" set SYSC=sys.c fmsys.c
%CC% -fe=%OUT%\dskfmt.exe dskfmt.c dskcore.c track.c mkfs.c %SYSC% %HW% -fo=..\build\%T%\
if "%T%"=="FM11" %CC% -fe=%OUT%\format.exe format.c fmsys.c dskcore.c track.c mkfs.c %HW% -fo=..\build\%T%\
if "%T%"=="FM11" %CC% -fe=%OUT%\sys.exe sysmain.c sys.c fmsys.c dskcore.c track.c %HW% -fo=..\build\%T%\
popd
