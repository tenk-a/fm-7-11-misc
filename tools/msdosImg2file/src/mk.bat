rem msdosImg2file: MinGW gcc (MSVC: cl /O2 /I..\..\common\src msdosImg2file.c)
@echo off
if not exist ..\bin mkdir ..\bin
gcc -std=c99 -Wall -Wextra -O2 -I..\..\common\src -o ..\bin\msdosImg2file.exe msdosImg2file.c
