# MS-DOS 4.0 for the FM-11 EX/BS

MS-DOS 4.0 の FM-11 EX/BS 移植版のディスクイメージ。  
IBM PC のテキスト VRAM と同じ画面、Shift-JIS の表示、
DOS/V の簡易 API が使える。使い方は [MANUAL.md](MANUAL.md)。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## ディスク

| ファイル       | 内容                                                                             |
|----------------|----------------------------------------------------------------------------------|
| `md11xtdv.d77` | 2HD。ツール入り。XT + DOS/V で起動                                               |
| `md11wddv.d77` | 2HD。ツール入り。広いメモリ + DOS/V で起動                                       |
| `md11base.d77` | 2HD。MS-DOS 4.0 と FM-11 用のコマンド                                            |
| `md10base.d77` | 2D。base の 1 枚目 (起動ディスク)                                                |
| `md10bas2.d77` | 2D。base の 2 枚目 (残りのコマンド)                                              |
| `md11_hdd.img` | 起動できるハードディスク (30MB + 10MB、全部入り)。`drivewire-svr` にも流用できる |
| `md10dwbt.d77` | 2D。DriveWire のディスクを C: にして起動する                                     |

まずは `md11xtdv.d77`。2HD のドライブがなければ `md10base.d77`。

2D のディスクとハードディスクは、エミュレータ (Fm11.exe) だけで確かめた。
実機で確かめたのは 5 インチの 2HD だけ。

XT の構成にはメモリが 768KB 以上要る。
足りなければ CONFIG.SYS で `WIDE` を選ぶ。

## 入れ方

エミュレーターには d77 をそのまま入れる。  
実機では、`fm-7-11-misc-cmds.7z` の `dskimg_w` でディスクに書く。

```
dskimg_w md11xtdv.d77 B:
```

2HD は PC-98 か FM-11 で書ける。  
2D は FM-11 だけで、2HD から起動して C: か D: に書く
(実機では確かめていない)。

2HD から起動すると A: B: が 2HD、C: D: が 2D。2D から起動すると逆になる。
起動時に日付 (`2026-11-27` の形) と時刻を聞かれる。

## ディスクの内容

### md11xtdv / md11wddv

違いは CONFIG.SYS で選んである構成だけ。

- MS-DOS のコマンド: ASSIGN ATTRIB CHKDSK DEBUG FC FIND LABEL MEM MODE MORE
  SORT TREE XCOPY
- FM-11 用: `FORMAT` `SYS` `FM11MODE` (文字モード)、`FMNLS.SYS` (CHCP)、
  `FMANSI.SYS` (エスケープシーケンス)、`KEYT` (キーボードの確認)
- ディスクとイメージファイル: `DSKIMG_R` `DSKIMG_W` `DSKCPY` `DSKFMT`
- ハードディスク (エミュレータだけで確かめた): `FMHD.SYS` `FMHDFMT`
- DriveWire: `FMDW.SYS` (ディスク E:)、`DWTIME` (日付と時刻)
- かな漢字変換: `KKFEP`。F10 で入力の入/切
- Info-ZIP: `ZIP` `UNZIP`
- `VZ\`: VZ Editor (`VZIBMJ` `VZIBMAX`)、`VMAP` `ZCOPY`

### md11base / md10base + md10bas2

- MS-DOS のコマンド: APPEND ASSIGN ATTRIB BACKUP CHKDSK COMP DEBUG DISKCOMP
  DISKCOPY EDLIN EXE2BIN FC FIND JOIN LABEL MEM MODE MORE NLSFUNC PRINT RECOVER
  REPLACE RESTORE SHARE SORT SUBST TREE XCOPY
- FM-11 用: `FORMAT` `SYS` `FM11MODE` `FMNLS.SYS`

2D の 1 枚目には、ASSIGN CHKDSK DEBUG FIND LABEL MEM MODE MORE SORT TREE と
FM-11 用のものが入っている。2 枚目は B: に入れて使う。

### md11_hdd.img

起動できるハードディスクのイメージ。`drivewire-svr` にも流用できる。
区画は 2 つで、1 つ目 (30MB) に次のものが入っている。2 つ目 (10MB) は空。

- `DOS\`: MS-DOS のコマンド全部
- `CMDS\`: ツール全部と説明、`KKFEP` の全部入りの辞書
- `VZ\`: VZ Editor

### md10dwbt

起動に要るものと `FM11MODE` `FMNLS.SYS` `FMDW.SYS` `DWTIME` `FMHD.SYS`
`FMHDFMT` だけが入っている。
コマンドなどは、RS-232C でつないだホストの `md11_hdd.img` (C:) のものを使う。
PATH は通してある。

## ハードディスク

`md11_hdd.img` は、起動できるハードディスク (M2242B) のイメージ。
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
`drivewire-svr` には、ハードディスクのイメージ `md11_hdd.img` をそのまま
流用できる。

ホストで、FM-11 を起動する前に動かしておく
(`drivewire-svr` は `fm-7-11-misc-cmds.7z` にある)。

```
drivewire-svr -s COM3 -b 19200 -0 md11_hdd.img
```

`-0` の前に `-n 2` を付けると、2 つ目の区画を使う。

速さは FM-11 の DIP スイッチに合わせる。19200 bps でうまく動かないときは、
両方を 9600 bps にしてみる。

md10dwbt で起動すると C:、md11xtdv か md11wddv で起動すると E: になる
(md11xtdv と md11wddv でも、2D のインターフェースが無ければ C:)。
md11xtdv と md11wddv では、PATH を通すとそのまま使える。

```
PATH A:\;A:\VZ;E:\DOS;E:\CMDS
```

ハードディスクとして使っている間は、`drivewire-svr` に指定しない。

## 前の版 (2026-12-20) からの変更

- FM-11 の2HD の track 0 について勘違いして単密 128byte*26セクタにしていたが、
  必要なかったので日本の一般的な2HD(1024byte*8セクタ) に修正
- 前記にあわせて dskimg_?, dskfmt, dskcpy 等も修正
- HDD 起動可能に修正
  - FMHDFMT 引数変更。ドライブ指定や起動指定(`FMHDFMT 0 /S`)。
- 起動できるハードディスクのイメージ `md11_hdd.img` を追加
- `md11dwbt.d77` をやめた。`drivewire-svr` には `md11_hdd.img` を使う

## ライセンス

MS-DOS 4.0 は MIT License (Microsoft)。
付属のソフトのものも、各ディスクの中にある。
