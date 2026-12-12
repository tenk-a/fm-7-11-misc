# fm11bios

FM-11 EX/BS で、PC/XT 向けの DOS を動かすための部品。
起動部 (ステージ 0)、IBM PC の ROM BIOS の代わりをする常駐部 (BIOS シム)、
DOS の上で使う小さなコマンドとドライバからなる。

MS-DOS 4.0 版 (`86/MS-DOS/v4.0-FM11`) と EDR-DOS 版 (`86/edrdos/fm11`) の
起動ディスクに入っている。単独で入れるものではなく、
それぞれのディスクイメージを使う。

## 入っているもの

| ファイル       | 中身                                                          |
|----------------|---------------------------------------------------------------|
| (ブート領域)   | ステージ 0 と BIOS シム。ファイルとしては見えない             |
| `FM11MODE.COM` | 文字モードの表示と切り替え                                    |
| `FMNLS.SYS`    | `CHCP 932` / `CHCP 437` を使えるようにする                    |
| `FMANSI.SYS`   | 画面出力の ESC の並び (PC-98 の MS-DOS と同じもの) を解釈する |
| `FMDW.SYS`     | ホストのディスクイメージを RS-232C 経由のドライブにする       |
| `DWTIME.COM`   | DriveWire のホストから日付と時刻をもらう                      |
| `FMGX.COM`     | テキスト VRAM の画面を、色付きでグラフィック画面に描く        |

## 使い方

くわしい説明は MS-DOS 4.0 版の手引き (`86/MS-DOS/v4.0-FM11/MANUAL.md`)。
EDR-DOS 版でも同じに使える。

### CONFIG.SYS の `REM FM11=` 行

CONFIG.SYS の先頭 512 バイト以内に次の行を書くと、
起動時にシムが画面とメモリの構成を決める (DOS は REM として読み飛ばす)。

```
REM FM11=[XT | DOSV | WIDE] [RAW | 437 | SJIS | AX | DOSV] [FM] [EX | BS] [FD2]
```

| 語                             | 中身                                                     |
|--------------------------------|----------------------------------------------------------|
| `XT`                           | B800h のテキスト VRAM、AX 風の Shift-JIS、DOS/V API、EMS |
| `DOSV`                         | 広いメモリ + DOS/V 方式の仮想 VRAM                       |
| `WIDE`                         | 広いメモリ。テキスト VRAM なし (書かないとこれ)          |
| `RAW` `437` `SJIS` `AX` `DOSV` | 文字モード                                               |
| `FM`                           | テキスト VRAM を使わず、FM-11 の画面へ直接出す           |
| `EX` (`AD`) / `BS` (`AD2`)     | 漢字をシムが描く / サブ ROM が描く (FM-11BS、AD2 以降)   |
| `FD2`                          | フロッピーを起動した側の 2 台だけにする                  |

行が無いときは `XT`。

### コマンドとドライバ

```
FM11MODE [RAW | 437 | SJIS | AX | DOSV] [FM] [EX | BS]
DEVICE=FMNLS.SYS
DEVICE=FMANSI.SYS
DEVICE=FMDW.SYS
DWTIME
FMGX [/U]
```

- `FM11MODE`: 引数なしで今のモードと構成を表示する。
  指定しなかった部分は今のまま。
- `FMNLS.SYS`: `CHCP 932` で AX モード、`CHCP 437` で 437 モードになる。
  引数なしの `CHCP` は、Shift-JIS のあるモード (AX、DOSV) なら 932、
  ほかは 437 と答える。
- `FMDW.SYS`: ホストで DriveWire 3 互換のサーバーを動かしておく。
  ドライブは E: (2D のインターフェースが無いときと `FD2` のときは C:)。
- `DWTIME`: ホストが答えないときは何もせずに戻る。
- `FMGX`: `XT` と `DOSV` の構成で使う。`FMGX` で常駐し、`FMGX /U` で外す。

## 制限

- 背景色は 1 色。点滅は出ない。
- プリンタ (INT 17h) は無い。
- BIOS を通さずに PC のハードウェアを直接操作するプログラムは動かない。

## ライセンス

zlib License ([LICENSE](LICENSE))。
`thirdparty/` のフォントは public domain (各フォルダの `README.md`)。

## 関連文書

- ビルド: [doc/build.md](doc/build.md)
- 内部の作りとハードウェア: [doc/tec_memo.md](doc/tec_memo.md)
