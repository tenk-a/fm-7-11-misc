@echo off
rem build_dos.bat: the DOS savers on Windows (nasm, gcc in PATH): bin\dos\SAVESUB.COM SAVEBIOS.COM RS232T.COM romdisk.2hd .d77
setlocal
pushd "%~dp0.."
if not exist bin\dos mkdir bin\dos
if not exist build\dos mkdir build\dos
if not exist build\tools mkdir build\tools
for %%N in (SAVESUB SAVEBIOS RS232T) do nasm -f bin -o bin/dos/%%N.COM src/dos/%%N.ASM || goto fail
gcc -O2 -static -o build\tools\mkromdisk.exe src\dos\mkromdisk.c || goto fail
nasm -f bin -DSUB_LBA=21 -DBIOS_LBA=101 -o build/dos/romdisk.bin src/dos/romdisk.asm || goto fail
build\tools\mkromdisk.exe build bin\dos\romdisk.2hd build\dos\romdisk.bin || goto fail
build\tools\mkromdisk.exe d77 bin\dos\romdisk.2hd bin\dos\romdisk.d77 || goto fail
popd
exit /b 0
:fail
popd
echo build_dos.bat: failed
exit /b 1
