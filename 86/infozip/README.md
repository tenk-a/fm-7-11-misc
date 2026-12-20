# infozip (MS-DOS 16 ビット版)

Info-ZIP の UnZip 6.0 と Zip 3.0 を、MS-DOS (8086) 用にビルドしたもの。
FM-11 の MS-DOS 4.0 と EDR-DOS の、ツール入りのディスクに入っている。

ビルドは [doc/build.md](doc/build.md)。

## 使い方

```
ZIP -r D.ZIP D      フォルダ D を D.ZIP にまとめる
UNZIP -v D.ZIP      一覧
UNZIP -t D.ZIP      検査
UNZIP D.ZIP         今のフォルダへ展開
```

ほかのディスクで使うときは、AUTOEXEC.BAT に `SET TZ=JST-9` を入れる。

## ライセンス

Info-ZIP license (BSD 系)。バイナリを配るときは `UNZIP.LIC`、`ZIP.LIC` を
一緒に入れる。
