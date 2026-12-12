# infozip (MS-DOS 16 ビット版)

Info-ZIP の UnZip 6.0 と Zip 3.0 を、Open Watcom で 8086 用 (large model) に
ビルドしたもの。
FM-11 EX/BS (MS-DOS 4.0 / EDR-DOS + `86/fm11bios` の BIOS) で、
zip の作成と展開に使う。
Info-ZIP のソースには手を入れていない。

## 入れ方
- `bin/UNZIP.EXE`、`bin/ZIP.EXE` を DOS のディスクに写す。
- MS-DOS 4.0 と EDR-DOS のディスクイメージのうち、名前が `wddv` / `xtdv` で
  終わるもの (`md11xtdv.d77` など) には入っている。
  2D 版は 3 枚目に UNZIP だけが入る。
  イメージの名前と中身は、リポジトリの `doc/diskimage.md` にある。
- 環境変数 `TZ` が無いと警告が出る。`SET TZ=JST-9` を AUTOEXEC.BAT などに
  入れておく。

## 使い方
オプションは Info-ZIP の UnZip 6.0 / Zip 3.0 のまま。
```
ZIP -r D.ZIP D      フォルダ D を D.ZIP にまとめる
UNZIP -v D.ZIP      一覧
UNZIP -t D.ZIP      検査
UNZIP D.ZIP         今のフォルダへ展開
```

## 制限
- Zip が作る zip の中の名前は小文字になる。

## ライセンス
Info-ZIP license (BSD 系)。バイナリを配るときは `UNZIP.LIC`、
`ZIP.LIC` を一緒に入れる。

## 関連文書
- ビルド: `doc/build.md`
