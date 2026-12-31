# Enhanced DR-DOS for the FM-11 EX/BS

Enhanced DR-DOS (SvarDOS/edrdos。以下 EDR-DOS) の FM-11 EX/BS 移植版の
ディスクイメージ。付属の外部コマンドは MS-DOS 4.0 のもの。  
IBM PC のテキスト VRAM と同じ画面、Shift-JIS の表示、
DOS/V の簡易 API が使える。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## ディスク

| ファイル       | 内容                                                                             |
|----------------|----------------------------------------------------------------------------------|
| `ed11xtdv.d77` | 2HD。ツール入り。XT + DOS/V で起動                                               |
| `ed11wddv.d77` | 2HD。ツール入り。広いメモリ + DOS/V で起動                                       |
| `ed11base.d77` | 2HD。EDR-DOS と MS-DOS 4.0、FM-11 用のコマンド                                   |
| `ed10base.d77` | 2D。base の 1 枚目 (起動ディスク)                                                |
| `ed10bas2.d77` | 2D。base の 2 枚目 (残りのコマンド)                                              |
| `ed11_hdd.img` | 起動できるハードディスク (30MB + 10MB、全部入り)。`drivewire-svr` にも流用できる |
| `ed10dwbt.d77` | 2D。DriveWire のディスクを C: にして起動する                                     |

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
- ハードディスク (エミュレータだけで確かめた): `FMHD.SYS` `FMHDFMT`
- DriveWire: `FMDW.SYS` (ディスク E:)、`DWTIME` (日付と時刻)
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

### ed11_hdd.img

起動できるハードディスクのイメージ。`drivewire-svr` にも流用できる。
区画は 2 つで、1 つ目 (30MB) に次のものが入っている。2 つ目 (10MB) は空。

- `DOS\`: MS-DOS のコマンド全部
- `CMDS\`: ツール全部と説明、`KKFEP` の全部入りの辞書
- `VZ\`: VZ Editor

### ed10dwbt

起動に要るものと `FM11MODE` `FMNLS.SYS` `FMDW.SYS` `DWTIME` `FMHD.SYS`
`FMHDFMT` だけが入っている。
コマンドなどは、RS-232C でつないだホストの `ed11_hdd.img` (C:) のものを使う。
PATH は通してある。

## ハードディスク

`ed11_hdd.img` は、起動できるハードディスク (M2242B) のイメージ。
Fm11.exe では HDD0 に指定し、DIP スイッチの起動の設定をハードディスクに
する。C: と D: がハードディスクの 2 つの区画、A: B: が 2HD、
E: が DriveWire になる。

エミュレータ (Fm11.exe) だけで確かめた。実機では確かめていない。

フロッピーから起動したときも、1 台目を 32MB までの 1 つのドライブとして
使える。

1. CONFIG.SYS の `REM DEVICE=FMHD.SYS` の `REM ` を消して起動し直す。
2. 初めて使うディスクは `FMHDFMT 0` でフォーマットする。
   **ディスクの中身はすべて消える。**

`FMHDFMT 0 /S` でフォーマットすると、起動ディスクになる。
このディスクは `FMHD.SYS` なしでドライブになる。

## DriveWire

RS-232C でつないだホストのディスクイメージを、ドライブとして使う。
`drivewire-svr` には、ハードディスクのイメージ `ed11_hdd.img` をそのまま
流用できる。

ホストで、FM-11 を起動する前に動かしておく
(`drivewire-svr` は `fm-7-11-misc-cmds.7z` にある)。

```
drivewire-svr -s COM3 -b 19200 -0 ed11_hdd.img
```

`-0` の前に `-n 2` を付けると、2 つ目の区画を使う。

速さは FM-11 の DIP スイッチに合わせる。19200 bps でうまく動かないときは、
両方を 9600 bps にしてみる。

ed10dwbt で起動すると C:、ed11xtdv か ed11wddv で起動すると E: になる
(ed11xtdv と ed11wddv でも、2D のインターフェースが無ければ C:)。
ed11xtdv と ed11wddv では、PATH を通すとそのまま使える。

```
PATH A:\;A:\VZ;E:\DOS;E:\CMDS
```

ハードディスクとして使っている間は、`drivewire-svr` に指定しない。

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

## 前の版 (2026-12-20) からの変更

- FM-11 の2HD の track 0 について勘違いして単密 128byte*26セクタにしていたが、
  必要なかったので日本の一般的な2HD(1024byte*8セクタ) に修正
- 前記にあわせて dskimg_?, dskfmt, dskcpy 等も修正
- HDD 起動可能に修正
  - FMHDFMT 引数変更。ドライブ指定や起動指定(`FMHDFMT 0 /S`)。
- 起動できるハードディスクのイメージ `ed11_hdd.img` を追加
- `ed11dwbt.d77` をやめた。`drivewire-svr` には `ed11_hdd.img` を使う

## ライセンス

EDR-DOS は `LICENSE.HTM`、MS-DOS 4.0 のコマンドは `LICENSE` (MIT License)。
付属のソフトのものも、各ディスクの中にある。
