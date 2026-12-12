@echo off
rem build.bat: the Windows build of 86\fm11bios (nasm and g++ in PATH), see build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" %*
