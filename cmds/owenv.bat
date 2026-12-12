@echo off
rem owenv.bat: set WATCOM, PATH, INCLUDE for Open Watcom v2 on Windows: the wcl in PATH, %WATCOM%, or thirdparty\watcom
where wcl >nul 2>nul
if not errorlevel 1 exit /b 0
if defined WATCOM if exist "%WATCOM%\binnt64\wcl.exe" goto found
set "WATCOM=%~dp0..\thirdparty\watcom"
if exist "%WATCOM%\binnt64\wcl.exe" goto found
set WATCOM=
echo owenv.bat: no Open Watcom (set WATCOM, or run setup.bat)
exit /b 1
:found
set "PATH=%WATCOM%\binnt64;%WATCOM%\binnt;%PATH%"
set "INCLUDE=%WATCOM%\h"
set "EDPATH=%WATCOM%\eddat"
exit /b 0
