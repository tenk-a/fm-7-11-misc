# fm11bios の使い方

FM-11 EX/BS 用の DOS の構成と、付属のコマンドとドライバ。
MS-DOS 4.0 版の手引きは `86/MS-DOS/v4.0-FM11/MANUAL.md`。

2D のフロッピー、ハードディスク、BREAK キーは、エミュレータ (Fm11.exe)
だけで確かめた。

## CONFIG.SYS の `REM FM11=` 行

CONFIG.SYS の先頭 512 バイト以内に書くと、起動時に画面とメモリの構成が
決まる。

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

## コマンドとドライバ

```
FM11MODE [RAW | 437 | SJIS | AX | DOSV] [FM] [EX | BS]
DEVICE=FMNLS.SYS
DEVICE=FMANSI.SYS
DEVICE=FMDW.SYS
DEVICE=FMHD.SYS
FMHDFMT [/F]
DWTIME
FMGX [/U]
```

- `FM11MODE`: 引数なしで今のモードと構成を表示する。
- `FMNLS.SYS`: `CHCP 932` で AX モード、`CHCP 437` で 437 モードになる。
- `FMDW.SYS`: ホストで DriveWire 3 互換のサーバーを動かしておく。
  ドライブは E: (2D のインターフェースが無いときと `FD2` のときは C:)。
- `FMHD.SYS`: 1 台目のハードディスクを、32MB までの 1 つのドライブにする。
  起動はできない。
- `FMHDFMT`: `/F` でフォーマットする。**ディスクの中身はすべて消える。**
  `/F` なしでは型番と今の中身を表示する。
- `FMGX`: `XT` と `DOSV` の構成で使う。`FMGX` で常駐し、`FMGX /U` で外す。

`FMHDFMT` は、M2231B、M2232B、M2233B、M2234B を FM-11 用 MS-DOS 2.11 の
配置でフォーマットする。ほかの型番は独自の配置になる。
