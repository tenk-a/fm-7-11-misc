# tools

| フォルダ              | 内容                                                                                                                                           |
|-----------------------|------------------------------------------------------------------------------------------------------------------------------------------------|
| `dskimg/`             | dskimg_r / dskimg_w / dskcpy / dskfmt (PC-98、PC/AT、FM-11、ホスト)。ディスク <-> イメージ。読めなかったセクタは `.imh`。zip にもできる (`-z`) |
| `msdosImg2file/`      | MS-DOS (FAT12/16/32) と X68000 Human68k (XDF / DIM / HDF / HDS) のイメージからファイルを取り出す。tree / ls / get / check / info               |
| `os9img2file/`        | OS-9 (RBF) のイメージからファイルを取り出す。tree / get                                                                                        |
| `mkdwdisk/`           | FM-11 MS-DOS の DriveWire 用 30MB FAT12 イメージを作る (ファイル入れ、一覧、取り出し)                                                          |
| `drivewire-svr/`      | DriveWire のホスト (C++20、zlib)。DriveWire 4 (ディスク、時刻、プリンタ、仮想シリアルと仮想モデム)。シリアル / TCP、Linux / Windows            |
| `imgtod77/`           | 生の 2D / 2DD / 2HD イメージ (FM-11 の 2HD も) と D77 (D88) イメージの相互変換                                                                 |
| `kkdic/`              | kkfep (かな漢字変換 FEP) の辞書を作るツールと、変換の C 版                                                                                     |
| `pktping/`            | MS-DOS で LAN ボードとパケットドライバの動作を確かめる (ARP と ping だけ。TCP/IP ソフト不要)                                                   |
| `common/src/zipmem.h` | msdosImg2file と os9img2file が共有する zip + inflate                                                                                          |

使い方は各フォルダの `README.md`。

`dskimg` のビルド結果は、動く機種ごとに `dskimg/bin/` の
`PC98/` `PCAT/` `FM11/` `HOST/` に分かれる。
`HOST` はファイルをディスクとみなす版で、実物のディスクは扱わない。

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

## ライセンス

ツールごとのライセンス名は各 md、ライセンス文は [LICENSE](LICENSE)。
