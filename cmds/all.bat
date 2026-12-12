@echo off
rem all.bat [setup] [build] [dist]: the steps in this order (no argument: all three)
rem   setup  get the sources and the tools
rem   build  build the tools, the DOS and the disk images
rem   dist   collect the disk images into dist\
setlocal
set STEPS=%*
if "%STEPS%"=="" set STEPS=setup build dist
for %%S in (%STEPS%) do (
    if not exist "%~dp0%%S.bat" (echo all.bat: no step %%S& exit /b 1)
    call "%~dp0%%S.bat"
    if errorlevel 1 exit /b 1
)
exit /b 0
