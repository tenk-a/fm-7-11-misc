@echo off
rem env.bat: PATH for the build on Windows: thirdparty\bin (jwasm, as63), nasm, MinGW-w64 (gcc g++), Open Watcom v2 (owenv.bat)
rem   FM711MISC_MINGW = the bin folder of MinGW-w64 when gcc is not in PATH (config.bat may set it)
if exist "%~dp0..\thirdparty\bin" set "PATH=%~dp0..\thirdparty\bin;%PATH%"
where nasm >nul 2>nul
if errorlevel 1 if exist "%~dp0..\thirdparty\nasm\nasm.exe" set "PATH=%~dp0..\thirdparty\nasm;%PATH%"
where gcc >nul 2>nul
if not errorlevel 1 goto ow
if defined FM711MISC_MINGW if exist "%FM711MISC_MINGW%\gcc.exe" set "PATH=%FM711MISC_MINGW%;%PATH%"
where gcc >nul 2>nul
if errorlevel 1 if exist C:\msys64\mingw64\bin\gcc.exe set "PATH=C:\msys64\mingw64\bin;%PATH%"
:ow
call "%~dp0owenv.bat"
