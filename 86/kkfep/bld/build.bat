@echo off
rem build.bat: the Windows build of 86\kkfep (nasm in PATH), see build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" %*
