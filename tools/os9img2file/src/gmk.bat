rem for MinGW
if not exist ..\bin mkdir ..\bin
if not exist ..\build\inc\os9 mkdir ..\build\inc\os9
if not exist ..\build\inc\common mkdir ..\build\inc\common
copy /y ..\..\common\src\zipmem.h ..\build\inc\common\zipmem.h
copy /y ..\..\common\src\sjisname.h ..\build\inc\common\sjisname.h
gcc -Wall -O2 -DJAPANESE -I..\build\inc\os9 -o ..\bin\os9img2file.exe os9img2file.c
