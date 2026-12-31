@echo off
rem mk.bat: MinGW-w64 g++
setlocal
cd /d "%~dp0"
if not exist ..\bin mkdir ..\bin
if not exist ..\build mkdir ..\build
windres -O coff -o ..\build\dskcnv_res.o dskcnv.rc
if errorlevel 1 exit /b 1
g++ -O2 -std=c++11 -Wall -Wextra -static -o ..\bin\dskcnv.exe main.cpp disk.cpp image.cpp inflate.cpp fs.cpp fs_fat.cpp fs_os9.cpp fs_flex.cpp fs_basic.cpp util.cpp ..\build\dskcnv_res.o
if errorlevel 1 exit /b 1
copy /y dskcnv.ini ..\bin\ >nul
