@echo off
rem usage: src\build   (Open Watcom: set up with owsetenv.bat first)
pushd "%~dp0"
mkdir ..\bin 2>nul
mkdir ..\build 2>nul
wasm -q -ms -fo=..\build\rxstub.obj rxstub.asm
wcl -q -bt=dos -ms -za99 -wx -ox -fe=..\bin\pktping.exe -fo=..\build\ pktping.c ..\build\rxstub.obj
popd
