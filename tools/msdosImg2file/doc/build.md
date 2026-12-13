# msdosImg2file のビルド

標準 C99 の 1 ファイルで、外部ライブラリは使わない。
Windows、macOS、Linux で動く。

```
cd src
make            Linux / macOS (cc -std=c99 -O2。出力は bin/)
make win        Linux から Windows 版 (x86_64-w64-mingw32-gcc)
mk.bat          Windows (MinGW の gcc)
make test       試験 (zlib が要る)
```

Visual C++ では
`cl /O2 /I..\..\common\src src\msdosImg2file.c`。
