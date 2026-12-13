# drivewire-svr のビルド

```
sh bld/build.sh               WSL: Linux 版、Windows 版 (mingw-w64)、
                              試験 (linux win test を選べる、clean)
bld\build.bat [test]          Windows: MinGW-w64 の g++ と cmake
                              (C:\msys64\mingw64\bin を PATH に)
```

- CMake (3.20 以上)、C++20。
  出力は `bin/` (drivewire-svr、drivewire-svr.exe、dwtest、dwtest.exe)、
  途中のファイルは `build/`。
- 試験 `dwtest` は引数の誤りを確かめた後、drivewire-svr を tcp で起動し
  (`-p PORT`。シリアルの代わりに TCP で待つ、デバッグ用)、
  ゲストの代わりにディスクと仮想シリアルの要求を出して応答とイメージを
  確かめる
   (`ctest`、または `bin/dwtest bin/drivewire-svr [PORT]`。
   PORT+1 から PORT+3 も使う)。
   `dwtest --echo PORT` はエコーサーバになる。
