# os9img2file

https://github.com/tenk-a/misc/tree/master/getFD2Dos9

で公開していたツールの１つ os9img2file の改修版

改修作業の大半は AI (主:Claude code、副:codex) まかせ。

OS-9 / NitrOS-9 (RBF) のディスクイメージの中を一覧し、ファイルを取り出す。
元は getos9 v0.3 (k.murakami 氏。PC-AT 版は Gigo 氏)。

ライセンス: 元の getos9 はフリーソフト、改修部分は zlib License

## 使い方

```
os9img2file tree [option] IMAGE                 中を木の形で一覧する
os9img2file get  [option] [get-option] IMAGE    中のファイルを全部取り出す
```

| option  | 中身                                                         |
|---------|--------------------------------------------------------------|
| `-o#`   | LSN 0 の位置 (256 バイトのセクタ数)。指定しなければ探す (下) |
| `-k`    | ファイル名に Shift-JIS の漢字があるディスク (漢字 RBF) 用    |
| `-r#`   | LSN # のディレクトリを根にする                               |
| `-iIMI` | イメージ情報ファイル (`.imi`) を指定する                     |

| get-option | 中身                                                |
|------------|-----------------------------------------------------|
| `-dDIR`    | 出力するフォルダ (無ければ作る。既定は今のフォルダ) |
| `-eIMH`    | エラーセクタ情報ファイル (`.imh`) を指定する        |
| `-s`       | エラーセクタを含むファイルは出力しない              |
| `-q`       | メッセージを減らす                                  |

- IMAGE は生イメージ、D88 / D77、zip (イメージ + `.imh` + `.imi`)。
  同じ場所に IMAGE.imh、IMAGE.imi があれば、指定しなくても使う。
  `.imh` と `.imi` は `dskimg_r` が実機のディスクを読むときに作る。
- LSN 0 の位置は、`.imi` の `[volume] offset` にあればそこ。
  無ければ 0、32、39、52 セクタ目のうち、LSN 0 の中身 (総セクタ数など) が
  イメージに合う所を使う (39 は FM-11 の 2HD)。
- `.imi` から使うのは `[volume] offset` と、get では `[imh] file`、
  `[imh] sector_bytes`。項目の説明は msdosImg2file の md。
- `tree` は日時、大きさ、名前を出す。
- `get` は取り出したファイルに元の日時を付ける。
  同じ名前のファイルが出力先にあれば、そのファイルは飛ばす。
- エラーセクタにかかったファイルは `damaged:` と報告し、
  終わりに数を出す。1 つでもあれば終了コードは 2。

## ビルド

```
cd src
make            Linux / macOS (出力は bin/)
make win        MinGW で Windows 版
mk.bat          Visual C++ (gmk.bat は MinGW、bmk.bat は Borland C++)
```

ソースは Shift-JIS。`tools/allbuild.sh` `tools\allbuild.bat` でも作れる。
