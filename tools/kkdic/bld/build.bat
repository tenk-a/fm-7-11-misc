@echo off
rem build.bat: the Windows build of tools\kkdic (gcc in PATH), see build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" %*
