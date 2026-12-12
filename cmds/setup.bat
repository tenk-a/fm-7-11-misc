@echo off
rem setup.bat: clone the sources that are not in this repository, get the tools that are missing into thirdparty\
rem   FM711MISC_MSDOS_URL / _EDRDOS_URL / _VZ_URL / _CANNA_URL / _BRANCH change the places (config.bat may set them)
rem   FM711MISC_OW_URL / _NASM_URL / _JWASM_URL / _AS63_URL change the places of Open Watcom v2, NASM, JWasm, as63
rem   FM711MISC_UNZIP_URL / _ZIP_URL change the places of the Info-ZIP sources (git, tags 6.0 and 3.0)
rem   INFOZIP = a folder that already has unzip60 and zip30
setlocal
if exist "%~dp0config.bat" call "%~dp0config.bat"
pushd "%~dp0.."
where git >nul 2>nul
if errorlevel 1 (echo setup.bat: git not found& goto fail)
if not defined FM711MISC_MSDOS_URL set FM711MISC_MSDOS_URL=https://github.com/tenk-a/MS-DOS.git
if not defined FM711MISC_EDRDOS_URL set FM711MISC_EDRDOS_URL=https://github.com/tenk-a/edrdos.git
if not defined FM711MISC_VZ_URL set FM711MISC_VZ_URL=https://github.com/vcraftjp/VZEditor.git
if not defined FM711MISC_CANNA_URL set FM711MISC_CANNA_URL=https://github.com/canna-input/canna.git
if not defined FM711MISC_BRANCH set FM711MISC_BRANCH=fm11
if not defined FM711MISC_OW_URL set FM711MISC_OW_URL=https://github.com/open-watcom/open-watcom-v2/releases/download/Current-build/ow-snapshot.tar.xz
if not defined FM711MISC_NASM_URL set FM711MISC_NASM_URL=https://www.nasm.us/pub/nasm/releasebuilds/2.16.03/win64/nasm-2.16.03-win64.zip
if not defined FM711MISC_JWASM_URL set FM711MISC_JWASM_URL=https://github.com/Baron-von-Riedesel/JWasm.git
if not defined FM711MISC_AS63_URL set FM711MISC_AS63_URL=https://github.com/tenk-a/as63.git
if not defined FM711MISC_UNZIP_URL set FM711MISC_UNZIP_URL=https://github.com/LuaDist/unzip.git
if not defined FM711MISC_ZIP_URL set FM711MISC_ZIP_URL=https://github.com/LuaDist/zip.git
if not exist 86\MS-DOS\v4.0 (
    echo == 86\MS-DOS
    git clone -b %FM711MISC_BRANCH% -c core.autocrlf=true "%FM711MISC_MSDOS_URL%" 86\MS-DOS
    if errorlevel 1 goto fail
)
if not exist 86\edrdos\fm11 (
    echo == 86\edrdos
    git clone -b %FM711MISC_BRANCH% -c core.autocrlf=false "%FM711MISC_EDRDOS_URL%" 86\edrdos
    if errorlevel 1 goto fail
)
if not exist 86\VZEditor\SRC (
    echo == 86\VZEditor
    git clone -c core.autocrlf=false "%FM711MISC_VZ_URL%" 86\VZEditor
    if errorlevel 1 goto fail
)
if not exist tools\kkdic\thirdparty\canna\dic (
    echo == tools\kkdic\thirdparty\canna
    git clone --depth 1 -b release-3.7p3 -c core.autocrlf=false "%FM711MISC_CANNA_URL%" tools\kkdic\thirdparty\canna
    if errorlevel 1 goto fail
)

set T=%CD%\thirdparty
set TAR=%SystemRoot%\System32\tar.exe
if not exist "%T%\dl" mkdir "%T%\dl"
call cmds\env.bat >nul 2>nul
where gcc >nul 2>nul
if errorlevel 1 goto nogcc
where g++ >nul 2>nul
if errorlevel 1 goto nogcc

where wcl >nul 2>nul
if not errorlevel 1 (echo == Open Watcom v2: in PATH& goto owok)
echo == Open Watcom v2 -^> thirdparty\watcom
call :get ow-snapshot.tar.xz "%FM711MISC_OW_URL%"
if errorlevel 1 goto fail
if not exist "%T%\watcom" mkdir "%T%\watcom"
"%TAR%" -xf "%T%\dl\ow-snapshot.tar.xz" -C "%T%\watcom"
if errorlevel 1 goto fail
:owok

where nasm >nul 2>nul
if not errorlevel 1 (echo == NASM: in PATH& goto nasmok)
echo == NASM -^> thirdparty\nasm
call :get nasm-win64.zip "%FM711MISC_NASM_URL%"
if errorlevel 1 goto fail
if not exist "%T%\nasm" mkdir "%T%\nasm"
"%TAR%" -xf "%T%\dl\nasm-win64.zip" --strip-components=1 -C "%T%\nasm"
if errorlevel 1 goto fail
:nasmok

if exist "%T%\bin\jwasm.exe" (echo == JWasm: thirdparty\bin\jwasm.exe& goto jwok)
echo == JWasm -^> thirdparty\bin\jwasm.exe
if not exist "%T%\jwasm-src\src" git clone "%FM711MISC_JWASM_URL%" "%T%\jwasm-src" || goto fail
if not exist "%T%\bin" mkdir "%T%\bin"
pushd "%T%\jwasm-src"
set L=
for %%F in (src\*.c) do if /i not "%%~nxF"=="trmem.c" call set L=%%L%% src\%%~nxF
gcc -O2 -DNDEBUG -D__NT__ -std=gnu99 -fomit-frame-pointer -Isrc/H -s -static -o "%T%\bin\jwasm.exe" %L%
popd
if not exist "%T%\bin\jwasm.exe" goto fail
:jwok

if exist "%T%\bin\as63.exe" (echo == as63: thirdparty\bin\as63.exe& goto asok)
echo == as63 -^> thirdparty\bin\as63.exe
if not exist "%T%\as63\src" git clone -c core.autocrlf=false "%FM711MISC_AS63_URL%" "%T%\as63" || goto fail
if not exist "%T%\bin" mkdir "%T%\bin"
pushd "%T%\as63\src"
gcc -DNDEBUG -O2 -s -static -o "%T%\bin\as63.exe" as63.c gencode.c macro.c optab.c objout.c
popd
if not exist "%T%\bin\as63.exe" goto fail
:asok

if not defined INFOZIP goto izown
if exist "%INFOZIP%\unzip60\unzip.c" if exist "%INFOZIP%\zip30\zip.c" (echo == Info-ZIP sources: %INFOZIP%& goto izok)
echo setup.bat: no unzip60 and zip30 in INFOZIP=%INFOZIP%
goto fail
:izown
if exist "%T%\infozip\unzip60\unzip.c" if exist "%T%\infozip\zip30\zip.c" (echo == Info-ZIP sources: thirdparty\infozip& goto izok)
echo == Info-ZIP sources (UnZip 6.0, Zip 3.0) -^> thirdparty\infozip
call :izget unzip60 unzip.c 6.0 "%FM711MISC_UNZIP_URL%" e6f05fa6e33366e2a7d007f924fc642267c6b001
if errorlevel 1 goto fail
call :izget zip30 zip.c 3.0 "%FM711MISC_ZIP_URL%" 7c7c4fa1500aa5c2c46396678cb768c0231067f6
if errorlevel 1 goto fail
:izok

popd
echo setup.bat: done
exit /b 0
:nogcc
echo setup.bat: gcc and g++ (MinGW-w64) not found: put its bin folder in PATH or in FM711MISC_MINGW
:fail
popd
echo setup.bat: failed
exit /b 1

:izget
if exist "%T%\infozip\%~1\%~2" exit /b 0
git clone --depth 1 -b %~3 -c core.autocrlf=false -c advice.detachedHead=false "%~4" "%T%\infozip\%~1"
if errorlevel 1 exit /b 1
git -C "%T%\infozip\%~1" rev-parse HEAD | findstr /i /c:"%~5" >nul
if errorlevel 1 (echo setup.bat: %~1: not the commit %~5& exit /b 1)
exit /b 0

:get
if not exist "%T%\dl\%~1" "%SystemRoot%\System32\curl.exe" -L --fail -o "%T%\dl\%~1" "%~2"
if not exist "%T%\dl\%~1" exit /b 1
if "%~3"=="" exit /b 0
certutil -hashfile "%T%\dl\%~1" SHA256 | findstr /i /c:"%~3" >nul
if errorlevel 1 (echo setup.bat: %~1: wrong sha256& exit /b 1)
exit /b 0
