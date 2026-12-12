# FM-11: 実機の ROM を保存する

Fujitsu FM-11 (EX/AD/ST/BS の 6809 と、EX/BS の 8088) の ROM をファイルに
写すツール群。エミュレータ用
(XM11 は `BOOT_11.ROM`, `SUBSYS11.ROM`, `KANJI.ROM`, `KANJI2.ROM`,
`ANKCG16.ROM` を要求する)。FM-7/FM-11 系の FLEX / UniFLEX / NitrOS-9 移植
(`~/proj/flex`, `~/proj/UniFlex`, `~/proj/nitros9`) のために作ったが、
それらの一部ではない。`make -C bld` で全部が `bin/` にできる (cc、g++、nasm、
as63 のソース、`flexdsk` のための flex リポジトリ、
定義のための NitrOS-9 リポジトリが要る)。
MS-DOS 用 (`bin/dos/`) だけなら Windows の `bld\build_dos.bat`
(nasm と MinGW-w64 の gcc を PATH に置く)。

| 名前                                  | 保存するもの                                                                    | 場所                                  |
|---------------------------------------|---------------------------------------------------------------------------------|---------------------------------------|
| `bin/dos/romdisk.2hd` / `romdisk.d77` | 8088 BIOS (4096) とサブ ROM (20480)。**起動ディスク、MS-DOS 不要**、8088 で起動 | `src/dos/` (`src/dos/README.md` 参照) |
| `SAVESUB.COM`, `SAVEBIOS.COM`         | 同じものを MS-DOS から                                                          | `src/dos/`                            |
| `SAVEROM B/S file`                    | ブート ROM (6809 モード、4096) / サブ ROM、FLEX 用                              | `src/flex/`                           |
| `saverom b/s file`                    | 同上、NitrOS-9 Level 1 用                                                       | `src/nitros9/`                        |

KANJI、KANJI2、ANK のフォント ROM はここのどれでも保存できない。  
メイン CPU にもサブ CPU にもメモリとして見えない
(サブ CPU は漢字 ROM を I/O 経由で読む)。保存するにはサブ CPU 上で
動くツールが要る。

## ディスクイメージからファイルを取り出す (実行後)
* FLEX: `~/proj/flex/tools/flexdsk get --raw -d DIR image.dsk NAME`
  (2HD は先に `~/proj/flex/FM11/tools/mk2hd --unpack IN.2hd OUT.dsk`)。  
  ファイルは 252 バイト単位のセクタ丸ごとなので、
  `head -c 4096` / `head -c 20480` で切る。
* NitrOS-9: ファイルシステムの始まり (2D イメージは 8192 バイト目、
  2HD イメージは 9984 バイト目) からイメージを切り出し、
  `os9 copy cut.dsk,boot_11.rom out.rom` を使う。  
* 起動ディスク: `build/tools/mkromdisk extract IMAGE DIR` (.2hd または .d77)。

## 使った事実 (公開情報のみ。Fm11.exe 1.2.4、2 MHz 固定モードで確認)
- ブート ROM: メイン CPU の `$5000-$5FFF` に見える。  
  `$FD93` bit0 = 0 で ROM、1 で RAM (MMR より優先)。
- サブ ROM: サブ CPU の `$B000-$FFFF` (20KB)。  
  サブモニタに FM-7 と同じ保守コマンド
  `3F "YAMAUCHI" 91 <src> <dst> <count> 90` があり
  (Fm11 の内蔵サブ ROM で確認)、サブ CPU のメモリを共有 RAM `$FC80`
  (サブ側 `$9F80`) に写す。64 バイトずつ ($9FC0 = メイン `$FCC0`) で 320 回。
- FLEX の FMS は、既定でバイト `$09` を空白圧縮の印として扱う。  
  バイナリを書くときは FCB+59 = `$FF` にする。
- 8088 側は、`$FC80-$FCFF` と `$FD00-$FDFF` が同じ番号の I/O ポート。  
  8088 BIOS は物理 `FF000-FFFFF` (Fm11 のモデル)。
- 8088 で起動したとき: ブート ROM が境界トラックの先頭 4 セクタ (512 バイト) を
  `07C0:0000` に読んで開始する (CS=07C0 IP=0、SS:SP=0000:1000、
  AX=7FFF BX=0002 CX=FFFF DX=0012)。FDC の転送は 8237 の DMA (チャネル 1、
  ポート 10h-23h)。6809 モードのようなポーリング転送は 8088 では効かない。
- XM7 のツール `SAVEROM.ASM` (CC BY-NC-SA、事実のみ参照) の保守コマンド形式を
  使った。ROM の中身は読んでいない・逆アセンブルしていない。

## 構成
`src/{dos,flex,nitros9}` ソース、`bld/` Makefile と実行スクリプト (PowerShell、
Windows 上の Fm11 用)、`bin/` 成果物、`build/` 中間物
(後 2 つはコミットしない)。

## 6809 モードの OS なしブートディスク: `ipl6809`

`make -C bld ipl6809` (as63 が要る。ソースは `cmds\setup.bat` が置く
`thirdparty/as63/src`、無ければ `~/proj/as63/src`。`AS63SRC=` で変更可) で
`bin/ipl6809/romdisk6809.2hd` と `.d77` ができる。
FM-11 を 6809 モード (メイン CPU = 6809) で 2HD から起動すると、
OS なしでブート ROM (4096) とサブ ROM (20480) をディスク自身に書いて止まる。
`bin/dos/romdisk` の 6809 版で、ディスクの形は同じ。

- 使い方: ディスクを 2HD ドライブ 0 に入れて 6809 モードで起動する。  
  「SAVING SUB ROM」の後に `.` が 80 個出て (1-2 分)、「DONE.
  TURN OFF THE POWER.」で終わる。電源を切る。書き込み禁止にしないこと
- 取り出し: ディスクをイメージに読み戻し (.2hd か .d77)、
  `build/tools/mkromdisk6809 extract IMAGE DIR` (`make -C bld tools` で作る) で
  `BOOT_11.ROM` と `SUBSYS11.ROM` が出る
- 失敗時の表示: `DISK WRITE ERROR`、`SUB CPU DOES NOT ANSWER`
- **未確認 (Fm11.exe が使えず、実機でも試していない)**:
  アセンブルとイメージ生成だけ確認した。ブート ROM がブートトラック先頭 4
  セクタを `$0400` に読む前提 (9dOS の ipl.asm と同じ)、
  2HD FDC の MFM 256 バイトセクタへの DMA 書き込み、
  サブ ROM の保守コマンドへの実機サブ CPU の応答
  (Fm11 の内蔵サブ ROM でしか確認されていない)

## RS-232C のテストディスク: `rs232test`

`make -C bld ipl6809` で `bin/ipl6809/rs232test.2hd` と `.d77` もできる。  
6809 モードで起動して、RS-232C チャネル 0 の送受信を確かめる OS なしの
ディスク。ホストの端末ソフト (8N1、DIP の速度) に `FM11 RS232 TEST READY` が
出れば送信が通っている。ホストから送ったバイト数、和、エラー、
先頭のバイトが FM-11 の画面とホストに出れば受信が通っている。  
**実機では未確認**。

## その他
実装・作業の大半は AI (主:Claude code、副:codex) まかせ。
