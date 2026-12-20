# fm11bios

FM-11 EX/BS で、PC/XT 向けの DOS を動かすための部品。
起動部 (ステージ 0)、IBM PC の ROM BIOS の代わりをする常駐部 (BIOS シム)、
DOS のコマンドとドライバからなる。

MS-DOS 4.0 版 (`86/MS-DOS/v4.0-FM11`) と EDR-DOS 版 (`86/edrdos/fm11`) の
起動ディスクに入っている。

| ファイル       | 中身                                                    |
|----------------|---------------------------------------------------------|
| `FM11MODE.COM` | 文字モードの表示と切り替え                              |
| `FMNLS.SYS`    | `CHCP 932` / `CHCP 437` を使えるようにする              |
| `FMANSI.SYS`   | エスケープシーケンス (PC-98 の MS-DOS と同じもの)       |
| `FMDW.SYS`     | ホストのディスクイメージを RS-232C 経由のドライブにする |
| `DWTIME.COM`   | DriveWire のホストから日付と時刻をもらう                |
| `FMHD.SYS`     | ハードディスクをドライブにする                          |
| `FMHDFMT.COM`  | ハードディスクをフォーマットする                        |
| `FMGX.COM`     | テキスト VRAM の画面を、色付きでグラフィック画面に描く  |

構成の選び方と各コマンドの使い方は [doc/usage.md](doc/usage.md)。

2D のフロッピー、ハードディスク、BREAK キーは、エミュレータ (Fm11.exe)
だけで確かめた。

## 制限

- 背景色は 1 色。点滅は出ない。
- プリンタ (INT 17h) は無い。
- PC のハードウェアを直接操作するプログラムは動かない。

## 関連文書

- 使い方: [doc/usage.md](doc/usage.md)
- ビルド: [doc/build.md](doc/build.md)
- 内部の作りとハードウェア: [doc/tec_memo.md](doc/tec_memo.md)

## ライセンス

zlib License ([LICENSE](LICENSE))。
`thirdparty/` のフォントは public domain。
