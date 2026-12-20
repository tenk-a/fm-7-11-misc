# MS-DOS 4.0 for the FM-11 EX/BS

MS-DOS 4.0 の FM-11 EX/BS 移植版のディスクイメージ。  
IBM PC のテキスト VRAM と同じ画面、Shift-JIS の表示、
DOS/V の簡易 API が使える。使い方は `MANUAL.md`。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## ディスク

| ファイル       | 内容                                       |
|----------------|--------------------------------------------|
| `md11xtdv.d77` | 2HD。ツール入り。XT + DOS/V で起動         |
| `md11wddv.d77` | 2HD。ツール入り。広いメモリ + DOS/V で起動 |
| `md11base.d77` | 2HD。MS-DOS 4.0 と FM-11 用のコマンド      |
| `md11dwbt.d77` | 2HD。DriveWire のディスクを C: にして使う  |
| `md10base.d77` | 2D。base の 1 枚目 (起動ディスク)          |
| `md10bas2.d77` | 2D。base の 2 枚目 (残りのコマンド)        |
| `md10dwbt.d77` | 2D。DriveWire のディスクを C: にして使う   |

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
- DriveWire: `FMDW.SYS` (ディスク E:)、`DWTIME` (日付と時刻)
- ハードディスク (エミュレータだけで確かめた): `FMHD.SYS` `FMHDFMT`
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

### md11dwbt / md10dwbt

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

## MANUAL.md にあって、この 7z に入っていないもの

- `md11dwhd.img` (DriveWire のホスト側イメージ)
- `md10kdic.d77` (KKFEP の全部入りの辞書)
- ツール入りのディスクの 2D 版

## 前の版 (2026-12-13) からの変更

- ハードディスク用の `FMHD.SYS` と `FMHDFMT` を足した
  (エミュレータだけで確かめた)。
- BREAK キーが、プログラムがキーを読んでいない間も効くようにした
  (エミュレータだけで確かめた)。
- `DSKIMG_R` `DSKIMG_W` `DSKCPY` `DSKFMT` が、フロッピー以外のドライブを
  断るようにした。

## ライセンス

MS-DOS 4.0 は MIT License (Microsoft)。
付属のソフトのものも、各ディスクの中にある。
