# infozip のビルド

Windows で行う。コマンドは `86\infozip` で実行する。

## ツール
- Open Watcom v2 (`wcc` `wasm` `wlink` を PATH に置く。
  リポジトリの `cmds\env.bat` を呼ぶと入る)。

## ソース
Info-ZIP の UnZip 6.0 と Zip 3.0 をそのまま使う。このフォルダには含まない。

- UnZip 6.0: https://github.com/LuaDist/unzip のタグ `6.0`
  (e6f05fa6e33366e2a7d007f924fc642267c6b001)
- Zip 3.0: https://github.com/LuaDist/zip のタグ `3.0`
  (7c7c4fa1500aa5c2c46396678cb768c0231067f6)
- Info-ZIP 自身のリポジトリは GitHub に無いので、配布物 (unzip60.tgz、
  zip30.tgz) と同じ中身に CMake 用のファイルを足した、この写しを使う。

1 つのフォルダの下に `unzip60`、`zip30` として置き、
そのフォルダを変数 `INFOZIP` で指定する。
リポジトリの `cmds\setup.bat` は、これを `thirdparty\infozip` に clone する。

## ビルド
```
set INFOZIP=<unzip60 と zip30 のあるフォルダ>
bld\build.bat
```
- `bin/UNZIP.EXE`、`bin/ZIP.EXE` と、それぞれのライセンス文 `bin/UNZIP.LIC`、
  `bin/ZIP.LIC` ができる。
- オプションは、元のソースの `msdos/makefile.wat` の 16 ビットの設定と同じ
  (`-ml -0`、CRC はアセンブラ版、Zip は `MEDIUM_MEM`)。

## 試験
```sh
sh bld/mktest.sh [展開を試す zip]
```
- Linux の sh で動かす。`86/fm11bios` の `cmds/mkfm11dos` と `bin/unified`、
  MS-DOS 4.0 のディスクの中身 (`86/MS-DOS/v4.0-FM11/bin/image/md11xtdv`) を
  使う。
- `build/test/izt.d77` (2HD、MS-DOS 4.0) を作る。
  `T1.BAT` で作成と一覧、`T2.BAT` で展開と `FC /B` の比較。
- zip を渡すと `H.ZIP` の名前で入り、`T1.BAT` が `UNZIP -t` で検査する。

## フォルダ
| フォルダ | 中身                             |
|----------|----------------------------------|
| `bld/`   | ビルドと試験ディスクのスクリプト |
| `bin/`   | UNZIP.EXE、ZIP.EXE とライセンス  |
| `build/` | 中間ファイル、試験ディスク       |
| `doc/`   | 文書                             |
