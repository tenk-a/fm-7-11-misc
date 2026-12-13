if not exist ..\bin mkdir ..\bin
if not exist ..\build\inc\os9 mkdir ..\build\inc\os9
if not exist ..\build\inc\common mkdir ..\build\inc\common
copy /y ..\..\common\src\zipmem.h ..\build\inc\common\zipmem.h
copy /y ..\..\common\src\sjisname.h ..\build\inc\common\sjisname.h
bcc32 -DJAPANESE -w -Ox -I..\build\inc\os9 -e..\bin\os9img2file.exe os9img2file.c
