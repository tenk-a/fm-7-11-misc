# dskimg のビルド

```
bld\build [PC98|PCAT|FM11|HOST]     (Open Watcom。先に owsetenv.bat か
                                     cmds\owenv.bat)
sh bld/build.sh [PC98|PCAT|FM11]    (Linux の Open Watcom。場所は WATCOM)
sh bld/build.sh LINUX               (Linux の cc)
```

`CMakeLists.txt` でも作れる (`DSKIMG_TARGET` で版を選ぶ)。
出力は `bin\版\`。
