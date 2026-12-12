# MS-DOS 4.0 for the FM-11 EX/BS (8088)

MS-DOS 4.0 の FM-11 EX/BS (8088) 移植版のディスクイメージ。  
IBM PC の ROM BIOS の代わりをする小さな常駐部の上で MS-DOS 4.0 が動く。
IBM のテキスト VRAM と同じ画面、Shift-JIS の表示、DOS/V の簡易 API がある。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 中身

| ファイル       | 内容                                                           |
|----------------|----------------------------------------------------------------|
| `README.md`    | この文書                                                       |
| `MANUAL.md`    | 使い方 (CONFIG.SYS、文字モード、付属のコマンド)                |
| `md11xtdv.d77` | 2HD。ツール入り。XT + DOS/V で起動                             |
| `md11wddv.d77` | 2HD。ツール入り。広いメモリ + DOS/V で起動                     |
| `md11base.d77` | 2HD。基本。MS-DOS 4.0 のコマンドと FM-11 用のコマンド          |
| `md11dwbt.d77` | 2HD。ホストの DriveWire のディスクを C: にして使う起動ディスク |
| `md10base.d77` | 2D。基本の 1 枚目 (起動ディスク)                               |
| `md10bas2.d77` | 2D。基本の 2 枚目 (残りのコマンド。起動しない)                 |
| `md10dwbt.d77` | 2D。ホストの DriveWire のディスクを C: にして使う起動ディスク  |

まずは `md11xtdv.d77`。2HD のドライブがなければ `md10base.d77` を使う。

## 要るもの

- FM-11 EX か BS と、2HD か 2D のフロッピー。
- メモリ。XT の構成は 768KB 以上。
  少ないときは CONFIG.SYS で `WIDE` の構成を選ぶ (`MANUAL.md`)。

## 入れ方

- エミュレーター: d77 をそのまま入れる。
- 実機: `fm-7-11-misc-cmds.7z` の `dskimg_w` で、DOS からディスクに書く。

  ```
  dskimg_w md11xtdv.d77 B:
  ```

  - 2HD: PC-98 (`PC98\`) か FM-11 (`FM11\`)。
  - 2D: FM-11 (`FM11\`) だけ。2HD で起動し、書き先は C: か D:。

- 2HD から起動すると A: B: が 2HD、C: D: が 2D。
  2D から起動すると A: B: が 2D、C: D: が 2HD。

時計がないので、起動時に日付 (`年-月-日`、例 `2026-11-27`) と時刻を聞かれる。

## ディスクごとの内容

### md11xtdv / md11wddv

2 枚の違いは、CONFIG.SYS で選んである画面とメモリの構成だけ。

- MS-DOS のコマンド: ASSIGN ATTRIB CHKDSK DEBUG FC FIND LABEL MEM MODE MORE
  SORT TREE XCOPY
- FM-11 用: `FORMAT` `SYS` `FM11MODE` (文字モード)、`FMNLS.SYS` (CHCP)、
  `FMANSI.SYS` (エスケープシーケンス)、`KEYT` (キーボードの確認)
- ディスクとイメージファイル: `DSKIMG_R` `DSKIMG_W` `DSKCPY` `DSKFMT`
- DriveWire: `FMDW.SYS` (ディスク E:)、`DWTIME` (日付と時刻)
- かな漢字変換: `KKFEP` と辞書 `KKDIC.DIC`。F10 で入力の入/切
- Info-ZIP: `ZIP` `UNZIP`
- `VZ\`: VZ Editor (`VZIBMJ` `VZIBMAX`)、`VMAP` `ZCOPY`

### md11base / md10base + md10bas2

- MS-DOS のコマンド: APPEND ASSIGN ATTRIB BACKUP CHKDSK COMP DEBUG DISKCOMP
  DISKCOPY EDLIN EXE2BIN FC FIND JOIN LABEL MEM MODE MORE NLSFUNC PRINT RECOVER
  REPLACE RESTORE SHARE SORT SUBST TREE XCOPY
- FM-11 用: `FORMAT` `SYS` `FM11MODE` `FMNLS.SYS`

2D 版は 2 枚に分けてある。1 枚目にあるのは ASSIGN CHKDSK DEBUG FIND LABEL MEM
MODE MORE SORT TREE と FM-11 用のもの。残りは 2 枚目にあり、B: に入れて使う。

### md11dwbt / md10dwbt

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

## MANUAL.md を読むときの注意

`MANUAL.md` に名前が出てくるもののうち、次はこの 7z に入っていない。
- `md11dwhd.img` (DriveWire のホスト側イメージ)
- `md10kdic.d77` (KKFEP の全部入りの辞書)
- ツール入りのディスクの 2D 版

## ライセンス

MS-DOS 4.0 は MIT License (Microsoft)。
付属のソフトのライセンスは、各ディスクの中の `LICENSE` `KKFEP.TXT` `KKDIC.TXT`
`ZIP.LIC` `UNZIP.LIC` `VZ\LICENSE` にある。
