rem basicImg2file: MinGW gcc (MSVC: cl /O2 /I..\..\common\src basicImg2file.c)
@echo off
if not exist ..\bin mkdir ..\bin
gcc -std=c99 -Wall -Wextra -O2 -I..\..\common\src -o ..\bin\basicImg2file.exe basicImg2file.c
