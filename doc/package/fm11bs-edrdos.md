# Enhanced DR-DOS for the FM-11 EX/BS

Enhanced DR-DOS (SvarDOS/edrdos。以下 EDR-DOS) の FM-11 EX/BS 移植版の
ディスクイメージ。付属の外部コマンドは MS-DOS 4.0 のもの。  
IBM PC のテキスト VRAM と同じ画面、Shift-JIS の表示、
DOS/V の簡易 API が使える。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## ディスク

| ファイル       | 内容                                           |
|----------------|------------------------------------------------|
| `ed11xtdv.d77` | 2HD。ツール入り。XT + DOS/V で起動             |
| `ed11wddv.d77` | 2HD。ツール入り。広いメモリ + DOS/V で起動     |
| `ed11base.d77` | 2HD。EDR-DOS と MS-DOS 4.0、FM-11 用のコマンド |
| `ed11dwbt.d77` | 2HD。DriveWire のディスクを C: にして使う      |
| `ed10base.d77` | 2D。base の 1 枚目 (起動ディスク)              |
| `ed10bas2.d77` | 2D。base の 2 枚目 (残りのコマンド)            |
| `ed10dwbt.d77` | 2D。DriveWire のディスクを C: にして使う       |

まずは `ed11xtdv.d77`。2HD のドライブがなければ `ed10base.d77`。

2D のディスクとハードディスクは、エミュレータ (Fm11.exe) だけで確かめた。
実機で確かめたのは 5 インチの 2HD だけ。

XT の構成にはメモリが 768KB 以上要る。
足りなければ CONFIG.SYS で `WIDE` を選ぶ。

## 入れ方

エミュレーターには d77 をそのまま入れる。  
実機では、`fm-7-11-misc-cmds.7z` の `dskimg_w` でディスクに書く。

```
dskimg_w ed11xtdv.d77 B:
```

2HD は PC-98 か FM-11 で書ける。
2D は FM-11 だけで、2HD から起動して C: か D: に書く
(実機では確かめていない)。

2HD から起動すると A: B: が 2HD、C: D: が 2D。2D から起動すると逆になる。
起動時に日付 (`2026-11-27` の形) と時刻を聞かれる。

## ディスクの内容

### ed11xtdv / ed11wddv

違いは CONFIG.SYS で選んである構成だけ。

- MS-DOS のコマンド: ASSIGN ATTRIB CHKDSK DEBUG FIND LABEL MEM MORE SORT TREE
  XCOPY
- FM-11 用: `FORMAT` `SYS` `FM11MODE` (文字モード)、`FMNLS.SYS` (CHCP)、
  `FMANSI.SYS` (エスケープシーケンス)
- ディスクとイメージファイル: `DSKIMG_R` `DSKIMG_W` `DSKCPY` `DSKFMT`
- DriveWire: `FMDW.SYS` (ディスク E:)、`DWTIME` (日付と時刻)
- ハードディスク (エミュレータだけで確かめた): `FMHD.SYS` `FMHDFMT`
- かな漢字変換: `KKFEP`。F10 で入力の入/切
- Info-ZIP: `ZIP` `UNZIP`
- `VZ\`: VZ Editor (`VZIBMJ` `VZIBMAX`)、`VMAP` `ZCOPY`

### ed11base / ed10base + ed10bas2

- MS-DOS のコマンド: APPEND ASSIGN ATTRIB CHKDSK COMP DEBUG DISKCOMP EXE2BIN FC
  FIND JOIN LABEL MEM MODE MORE NLSFUNC PRINT RECOVER REPLACE RESTORE SHARE
  SORT SUBST TREE XCOPY
- FM-11 用: `FM11MODE` `FMNLS.SYS`

FORMAT と SYS はツール入りのディスクにある。

2D の 1 枚目には、ASSIGN CHKDSK DEBUG FIND LABEL MEM MODE MORE SORT TREE と
FM-11 用のものが入っている。2 枚目は B: に入れて使う。

### ed11dwbt / ed10dwbt

起動に要るものと `FM11MODE` `FMNLS.SYS` `FMDW.SYS` `DWTIME` `FMHD.SYS`
`FMHDFMT` だけが入っている。
コマンドなどは、RS-232C でつないだホストのディスクイメージ (C:) に置く。

ホスト側のイメージは、`fm-7-11-misc-cmds.7z` の `mkdwdisk` で作る。
`DOS` `CMDS` `VZ` のフォルダには PATH が通っている。

```
mkdwdisk dw.img work\DOS work\CMDS
drivewire-svr -s COM3 -b 19200 -0 dw.img
```

速さは FM-11 の DIP スイッチに合わせる。19200 bps でうまく動かないときは、
両方を 9600 bps にしてみる。

FM-11 は、ホストを動かしてから起動する。

## ハードディスク

エミュレータ (Fm11.exe) だけで確かめた。実機では確かめていない。

1 台目を、32MB までの 1 つのドライブとして使える。起動はできない。

1. CONFIG.SYS の `REM DEVICE=FMHD.SYS` の `REM ` を消して起動し直す。
2. 初めて使うディスクは `FMHDFMT /F` でフォーマットする。
   **ディスクの中身はすべて消える。**

## CONFIG.SYS

画面とメモリの構成は、先頭近くの `REM FM11=` の行で選ぶ。
選べる構成が `REM REM FM11=...` の形で並べてあるので、
使う行だけ先頭の `REM ` を消し、ほかの行には付ける。

| 構成   | 内容                                            |
|--------|-------------------------------------------------|
| `XT`   | IBM のテキスト VRAM、Shift-JIS、EMS。通常はこれ |
| `DOSV` | 広いメモリ (約 988KB) + DOS/V 方式の仮想 VRAM   |
| `WIDE` | 広いメモリ (約 992KB)。テキスト VRAM なし       |

`VERSION=4.0` を外すと、MS-DOS 4.0 のコマンドが "Incorrect DOS version" で
止まる。

文字モードは `FM11MODE` か `CHCP 932` / `CHCP 437` で切り替える。  
FM-11 用のコマンドの説明は `fm11bs-msdos4.7z` の `MANUAL.md`。

## 前の版 (2026-12-13) からの変更

- ハードディスク用の `FMHD.SYS` と `FMHDFMT` を足した
  (エミュレータだけで確かめた)。
- BREAK キーが、プログラムがキーを読んでいない間も効くようにした
  (エミュレータだけで確かめた)。
- `DSKIMG_R` `DSKIMG_W` `DSKCPY` `DSKFMT` が、フロッピー以外のドライブを
  断るようにした。

## ライセンス

EDR-DOS は `LICENSE.HTM`、MS-DOS 4.0 のコマンドは `LICENSE` (MIT License)。
付属のソフトのものも、各ディスクの中にある。
