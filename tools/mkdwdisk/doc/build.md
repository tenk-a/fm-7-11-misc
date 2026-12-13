# mkdwdisk のビルド

Windows (MinGW-w64):

```
gcc -std=c99 -O2 -o bin\mkdwdisk.exe src\mkdwdisk.c
```

Linux:

```
make -C src
```

`bin/` にできる。
