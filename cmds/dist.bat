@echo off
rem dist.bat: collect the disk images of MS-DOS 4.0 and EDR-DOS into dist\fm11bs
setlocal
pushd "%~dp0.."
if not exist dist\fm11bs mkdir dist\fm11bs
for %%D in (86\MS-DOS\v4.0-FM11\diskimage 86\edrdos\fm11\diskimage) do (
    for %%F in (%%D\md*.d77 %%D\md*.img %%D\ed*.d77 %%D\ed*.img) do call :one "%%F"
)
popd
exit /b 0

:one
set N=%~n1
if /i "%N:~4%"=="priv" exit /b 0
if /i "%N:~4%"=="x512" exit /b 0
if /i "%N:~4%"=="x256" exit /b 0
copy /y %1 dist\fm11bs\ >nul
echo fm11bs\%~nx1
exit /b 0
