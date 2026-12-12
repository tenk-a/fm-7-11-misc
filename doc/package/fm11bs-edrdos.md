# Enhanced DR-DOS for the FM-11 EX/BS (8088)

Enhanced DR-DOS (SvarDOS/edrdos。以下 EDR-DOS) の FM-11 EX/BS (8088) 移植版の
ディスクイメージ。  
IBM PC の ROM BIOS の代わりをする小さな常駐部の上で EDR-DOS が動く。
付属の外部コマンドは MS-DOS 4.0 のもの。
IBM のテキスト VRAM と同じ画面、Shift-JIS の表示、DOS/V の簡易 API がある。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 中身

| ファイル       | 内容                                                            |
|----------------|-----------------------------------------------------------------|
| `README.md`    | この文書                                                        |
| `ed11xtdv.d77` | 2HD。ツール入り。XT + DOS/V で起動                              |
| `ed11wddv.d77` | 2HD。ツール入り。広いメモリ + DOS/V で起動                      |
| `ed11base.d77` | 2HD。基本。EDR-DOS と MS-DOS 4.0 のコマンド、FM-11 用のコマンド |
| `ed11dwbt.d77` | 2HD。ホストの DriveWire のディスクを C: にして使う起動ディスク  |
| `ed10base.d77` | 2D。基本の 1 枚目 (起動ディスク)                                |
| `ed10bas2.d77` | 2D。基本の 2 枚目 (残りのコマンド。起動しない)                  |
| `ed10dwbt.d77` | 2D。ホストの DriveWire のディスクを C: にして使う起動ディスク   |

まずは `ed11xtdv.d77`。2HD のドライブがなければ `ed10base.d77` を使う。

## 要るもの

- FM-11 EX か BS と、2HD か 2D のフロッピー。
- メモリ。XT の構成は 768KB 以上。
  少ないときは CONFIG.SYS で `WIDE` の構成を選ぶ。

## 入れ方

- エミュレーター: d77 をそのまま入れる。
- 実機: `fm-7-11-misc-cmds.7z` の `dskimg_w` で、DOS からディスクに書く。

  ```
  dskimg_w ed11xtdv.d77 B:
  ```

  - 2HD: PC-98 (`PC98\`) か FM-11 (`FM11\`)。
  - 2D: FM-11 (`FM11\`) だけ。2HD で起動し、書き先は C: か D:。

- 2HD から起動すると A: B: が 2HD、C: D: が 2D。
  2D から起動すると A: B: が 2D、C: D: が 2HD。

時計がないので、起動時に日付 (`年-月-日`、例 `2026-11-27`) と時刻を聞かれる。

## ディスクごとの内容

### ed11xtdv / ed11wddv

2 枚の違いは、CONFIG.SYS で選んである画面とメモリの構成だけ。

- MS-DOS のコマンド: ASSIGN ATTRIB CHKDSK DEBUG FIND LABEL MEM MORE SORT TREE
  XCOPY
- FM-11 用: `FORMAT` `SYS` `FM11MODE` (文字モード)、`FMNLS.SYS` (CHCP)、
  `FMANSI.SYS` (エスケープシーケンス)
- ディスクとイメージファイル: `DSKIMG_R` `DSKIMG_W` `DSKCPY` `DSKFMT`
- DriveWire: `FMDW.SYS` (ディスク E:)、`DWTIME` (日付と時刻)
- かな漢字変換: `KKFEP` と辞書 `KKDIC.DIC`。F10 で入力の入/切
- Info-ZIP: `ZIP` `UNZIP`
- `VZ\`: VZ Editor (`VZIBMJ` `VZIBMAX`)、`VMAP` `ZCOPY`

### ed11base / ed10base + ed10bas2

- MS-DOS のコマンド: APPEND ASSIGN ATTRIB CHKDSK COMP DEBUG DISKCOMP EXE2BIN FC
  FIND JOIN LABEL MEM MODE MORE NLSFUNC PRINT RECOVER REPLACE RESTORE SHARE
  SORT SUBST TREE XCOPY
- FM-11 用: `FM11MODE` `FMNLS.SYS`
- FORMAT、SYS、EDLIN、BACKUP、DISKCOPY は無い。
  FORMAT と SYS はツール入りのディスクにある。

2D 版は 2 枚に分けてある。1 枚目にあるのは ASSIGN CHKDSK DEBUG FIND LABEL MEM
MODE MORE SORT TREE と FM-11 用のもの。残りは 2 枚目にあり、B: に入れて使う。

### ed11dwbt / ed10dwbt

OS、`FM11MODE` `FMNLS.SYS` `FMDW.SYS` `DWTIME` だけの起動ディスク。
コマンドなどは、RS-232C でつないだホストのディスクイメージ (C:) に置く。

ホスト側のイメージは、この 7z には入っていない。
`fm-7-11-misc-cmds.7z` の `mkdwdisk` で作る。
`DOS` `CMDS` `VZ` のフォルダに入れたものは PATH に入る。  
例 (使いたいファイルを `work\DOS` と `work\CMDS` に置いておく):

```
mkdwdisk dw.img work\DOS work\CMDS
drivewire-svr -s COM3 -b 9600 -0 dw.img
```

ホストを先に動かしてから FM-11 を起動する。
ホストがなければ日付と時刻を聞き、C: は読めない。

## CONFIG.SYS

画面とメモリの構成は、CONFIG.SYS の先頭近くの `REM FM11=` の行で選ぶ。
付属のディスクは選べる構成を `REM REM FM11=...` の形で並べてある。
使いたい行の先頭の `REM ` を消し、ほかの行には `REM ` を付ける
(有効な行は 1 つだけ)。

| 構成   | 内容                                            |
|--------|-------------------------------------------------|
| `XT`   | IBM のテキスト VRAM、Shift-JIS、EMS。通常はこれ |
| `DOSV` | 広いメモリ (約 988KB) + DOS/V 方式の仮想 VRAM   |
| `WIDE` | 広いメモリ (約 992KB)。テキスト VRAM なし       |

- `COUNTRY=081,437,\COUNTRY.SYS`: 日付を年-月-日にする。
- `VERSION=4.0`: MS-DOS 4.0 のコマンドのためのもの。
  外すと "Incorrect DOS version" で止まる。

文字モードは `FM11MODE` か `CHCP 932` / `CHCP 437` で切り替える。
`FM11MODE` は引数なしで今のモードと構成を表示する。  
FM-11 用のコマンドの詳しい説明は `fm11bs-msdos4.7z` の `MANUAL.md`。

## ライセンス

EDR-DOS は `LICENSE.HTM`、MS-DOS 4.0 のコマンドは `LICENSE` (MIT License、
Microsoft)。どちらも各ディスクの中にある。
付属のソフトのライセンスは、ディスクの中の `KKFEP.TXT` `KKDIC.TXT` `ZIP.LIC`
`UNZIP.LIC` `VZ\LICENSE` にある。
