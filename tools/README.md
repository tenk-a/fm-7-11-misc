# tools

| フォルダ              | 内容                                                                                                                                                                      |
|-----------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `dskimg/`             | dskimg_r / dskimg_w / dskcpy / dskfmt (PC-98、PC/AT、FM-11、ホスト)。ディスク <-> イメージ。読めなかったセクタは `.imh`、読み方は `.imi` (予定)、zip に 3 つ入れる (`-z`) |
| `msdosImg2file/`      | MS-DOS (FAT12/16/32) と X68000 Human68k (XDF / DIM / HDF / HDS) のイメージからファイルを取り出す。tree / ls / get / check / info                                          |
| `os9img2file/`        | OS-9 (RBF) のイメージからファイルを取り出す。tree / get                                                                                                                   |
| `mkdwdisk/`           | FM-11 MS-DOS の DriveWire 用 30MB FAT12 イメージを作る (ファイル入れ、一覧、取り出し)                                                                                     |
| `drivewire-svr/`      | DriveWire のホスト (C++20、zlib)。DriveWire 4 (ディスク、時刻、プリンタ、仮想シリアルと仮想モデム)。シリアル / TCP、Linux / Windows                                       |
| `imgtod77/`           | 生の 2D / 2DD / 2HD イメージ (FM-11 の 2HD も) と D77 (D88) イメージの相互変換                                                                                            |
| `kkdic/`              | kkfep (かな漢字変換 FEP) の辞書を作るツールと、変換の C 版                                                                                                                |
| `pktping/`            | MS-DOS で LAN ボードとパケットドライバの動作を確かめる (ARP と ping だけ。TCP/IP ソフト不要)                                                                              |
| `common/src/zipmem.h` | msdosImg2file と os9img2file が共有する zip + inflate                                                                                                                     |

## 実機で使うツール

`dskimg` には、実機の MS-DOS で動く版が機種ごとにある。

| フォルダ | 動く所                        |
|----------|-------------------------------|
| `PC98\`  | PC-9801 / 9821 と互換機の DOS |
| `PCAT\`  | PC/AT 互換機の DOS            |
| `FM11\`  | FM-11 版 MS-DOS               |

- フォルダは `fm-7-11-misc-cmds.7z` ではその直下、ビルドした所では
  `dskimg\bin\` の下。
- イメージを実機のディスクに書くには、使う機種の `dskimg_w.exe` と
  イメージを DOS のドライブに写して、`dskimg_w IMAGE.d77 B:` とする。
- FM-11 の 2HD の起動ディスクは PC-98 と FM-11 で書ける。
  PC/AT の BIOS は FM-11 の先頭トラック (単密度) を扱えない。
- 2D のディスクに書けるのは FM-11 版だけ。

## 流れ

1. 実機のディスクを `dskimg_r` で読む: `IMAGE.img`、
   `IMAGE.imh` (エラーセクタ)、`IMAGE.imi` (読み方)、
   またはその 3 つが入った zip。
2. `msdosImg2file` / `os9img2file` でファイルを取り出す。どちらも
   - 生イメージ、D88 / D77、zip (img + imh + imi) を直接読める。
   - IMAGE.imh と IMAGE.imi が同じ場所にあれば自動で使う (`-eIMH`、
     `-iIMI` で指定も可)。
   - エラーセクタにかかったファイルを壊れているとして報告する
     (msdosImg2file は `[DAMAGED]`、os9img2file は get で `damaged:`。
     どちらも終了コード 2)。
3. `.imi` の項目は `msdosImg2file/README.md`。os9img2file が使うのは
   `[volume] offset` (そこに LSN 0 があるときだけ) と `[imh] file`、
   `[imh] sector_bytes`。

## ビルド

```
cd msdosImg2file/src && make test     (Linux / macOS。
                                      Windows は src/mk.bat か make win。
                                      出力は bin/)
cd os9img2file/src   && make          (同上。ソースは Shift-JIS)
```

まとめてビルドして、根の `cmds/` に集める:

```
sh allbuild.sh        Linux / macOS (WSL)。x86_64-w64-mingw32-gcc があれば
                      Windows 版の exe も
allbuild.bat          Windows。MinGW-w64 の gcc と cmake で exe、
                      WSL があれば Linux 版も
```

- 集めるだけなら `sh init.sh` か `init.bat`。
  各 `*/bin` (と `*/bin/HOST`) から Linux / macOS / Windows で
  動く実行ファイルを `cmds/` に写す。拡張子のないのが Linux (か macOS) 版、
  `.exe` が Windows 版。
- 名前が `test` で終わるもの、MS-DOS 用の exe は入れない。
  dskimg は Open Watcom (`wcl386` が PATH にあるとき) の HOST 版だけ。
- `cmds/` に集めた実行ファイルはコミットしない。

Windows の exe は MinGW でも作れることを確認 (macOS は未確認)。
os9img2file の D88 / zip 対応は、NitrOS-9 の D77 (2DD) の tree と、
zip + .imh の読み込みだけ試した。

## ライセンス

ツールごとのライセンス名は各 md、ライセンス文は [LICENSE](LICENSE)。
