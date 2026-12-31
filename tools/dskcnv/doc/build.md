# dskcnv のビルド

C++11 のコンパイラ (g++、clang++) と make。

```
cd src
make            Linux / macOS (出力は bin/)
make win        Linux から Windows 版 (x86_64-w64-mingw32-g++)
mk.bat          Windows (MinGW-w64 の g++)
make test       試験 (zlib の開発用ファイルも要る)
```

ソースの構成と、システムや形式の足し方は [tec_memo.md](tec_memo.md)。
