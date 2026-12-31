@echo off
rem package.bat [msdos4] [edrdos] [tools]: pack the images of dist\fm11bs, and the tools of cmds\ and dskimg for DOS with their notes (no argument: all)
rem   FM711MISC_PACKAGE = the folder for the *.7z (else package\ of ..\fm-7-11-misc, else package\)
setlocal
set TAR=%SystemRoot%\System32\tar.exe
pushd "%~dp0.."
set R=%CD%
if not exist "%TAR%" (echo package.bat: no %TAR%& goto fail)
set OUT=%FM711MISC_PACKAGE%
if not defined OUT if exist ..\fm-7-11-misc\cmds set OUT=%R%\..\fm-7-11-misc\package
if not defined OUT set OUT=%R%\package
if not exist "%OUT%" mkdir "%OUT%"
set STEPS=%*
if "%STEPS%"=="" set STEPS=msdos4 edrdos tools
for %%S in (%STEPS%) do (
    if not "%%S"=="msdos4" if not "%%S"=="edrdos" if not "%%S"=="tools" (echo package.bat: no step %%S& goto fail)
    call :do_%%S
    if errorlevel 1 (echo package.bat: %%S failed& goto fail)
)
popd
exit /b 0

:do_msdos4
call :pack fm11bs-msdos4 md 86\MS-DOS\v4.0-FM11 MANUAL.md
exit /b

:do_edrdos
call :pack fm11bs-edrdos ed
exit /b

:do_tools
call :tools
exit /b

:fail
popd
exit /b 1

:tools
set P=fm-7-11-misc-cmds
set C=dist\%P%
if not exist cmds\*.exe (echo package.bat: no cmds\*.exe, run build.bat first& exit /b 1)
if exist %C% rmdir /s /q %C%
mkdir %C%
copy /y doc\package\%P%.md %C%\README.md >nul
if errorlevel 1 (echo package.bat: no doc\package\%P%.md& exit /b 1)
copy /y tools\LICENSE %C%\LICENSE >nul
for %%T in (dskimg dskcnv drivewire-svr kkdic) do (
    call :tool %%T
    if errorlevel 1 exit /b 1
)
for %%V in (FM11 PC98 PCAT) do (
    call :dos %%V
    if errorlevel 1 exit /b 1
)
if exist "%OUT%\%P%.7z" del "%OUT%\%P%.7z"
"%TAR%" -a -c -f "%OUT%\%P%.7z" -C "%R%\dist" %P%
if errorlevel 1 exit /b 1
echo %OUT%\%P%.7z
exit /b 0

:tool
set HIT=
for %%E in (tools\%1\bin\*.exe tools\%1\bin\HOST\*.exe) do if exist cmds\%%~nxE (
    copy /y cmds\%%~nxE %C%\ >nul
    set HIT=1
)
if not defined HIT (echo package.bat: no exe of tools\%1, run build.bat first& exit /b 1)
if exist tools\%1\src\%1.ini copy /y tools\%1\src\%1.ini %C%\ >nul
copy /y tools\%1\README.md %C%\%1.md >nul
if errorlevel 1 (echo package.bat: no tools\%1\README.md& exit /b 1)
exit /b 0

:dos
if not exist tools\dskimg\bin\%1\dskimg_w.exe (echo package.bat: no tools\dskimg\bin\%1\*.exe, run build.bat first& exit /b 1)
mkdir %C%\%1
copy /y tools\dskimg\bin\%1\*.exe %C%\%1\ >nul
exit /b 0

:pack
set Z=%OUT%\%1.7z
set L=
for %%N in (11xtdv.d77 11wddv.d77 11base.d77 10base.d77 10bas2.d77 10dwbt.d77 11_hdd.img) do (
    if not exist dist\fm11bs\%2%%N (echo package.bat: no dist\fm11bs\%2%%N, run dist.bat first& exit /b 1)
    call set "L=%%L%% %2%%N"
)
if not exist dist\%1 mkdir dist\%1
copy /y doc\package\%1.md dist\%1\README.md >nul
if errorlevel 1 (echo package.bat: no doc\package\%1.md& exit /b 1)
set D= -C "%R%\dist\%1" README.md
:docs
if "%~3"=="" goto arc
if not exist "%R%\%~3\%~4" (echo package.bat: no %~3\%~4& exit /b 1)
set D=%D% -C "%R%\%~3" %~4
shift /3
shift /3
goto docs
:arc
if exist "%Z%" del "%Z%"
"%TAR%" -a -c -f "%Z%" -C "%R%\dist\fm11bs"%L%%D%
if errorlevel 1 exit /b 1
echo %Z%
exit /b 0
