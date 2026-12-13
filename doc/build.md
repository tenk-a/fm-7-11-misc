# ビルド (FM-11 8088: MS-DOS 4.0 / EDR-DOS)

FM-11 (8088) 用の MS-DOS 4.0 と EDR-DOS のディスクイメージを、
ソースから作る手順。Windows だけで行う。

## 要るツール

| ツール               | 使う所                                         |
|----------------------|------------------------------------------------|
| Git for Windows      | ソースの取得、EDR-DOS の版の文字列             |
| PowerShell           | `*.ps1` (Windows に付属)                       |
| DOSBox-X             | MS-DOS 4.0 本体、VZ Editor のビルド            |
| MinGW-w64 (gcc、g++) | ホスト側のツール (`mkfm11dos` `mkdwdisk` など) |
| NASM                 | BIOS シム、FM-11 用のコマンドとドライバ、kkfep |
| Open Watcom v2       | FORMAT、SYS、DSKIMG の類、EDR-DOS、ZIP、UNZIP  |
| JWasm                | EDR-DOS                                        |
| as63                 | BIOS シムのサブ CPU (6809) のルーチン          |

Git、DOSBox-X、MinGW-w64 は自分で入れておく。
NASM、Open Watcom v2、JWasm、as63 は、無ければ `cmds\setup.bat` が
`thirdparty\` に置く (インストールはしない)。

- DOSBox-X は `dosbox-x.exe` を PATH に置くか、
  その場所を環境変数 `FM711MISC_DOSBOX` に入れる。
- MinGW-w64 は `gcc.exe` のあるフォルダを PATH に置くか、
  環境変数 `FM711MISC_MINGW` に入れる。
- 環境変数は `cmds\config.bat` に書いておける (`set 名前=値` の並び)。
- NASM は PATH の `nasm`。無ければ `setup.bat` が Windows 版の zip を
  `thirdparty\nasm` に展開する。
- Open Watcom v2 は、次の順に探して、最初に見つかったものを使う。
  1. PATH にある `wcl`
  2. 環境変数 `WATCOM` のフォルダ (`binnt64\wcl.exe` があること)
  3. `thirdparty\watcom`。無ければ `setup.bat` が、Open Watcom v2 の
     スナップショット (`ow-snapshot.tar.xz`) を取ってきてここに展開する。
- JWasm は `setup.bat` がソースを取ってきて gcc でビルドし、
  `thirdparty\bin\jwasm.exe` に置く。
- as63 (6809 / 6309 のアセンブラ、tenk-a/as63) も同じで、ソースは
  `thirdparty\as63`、できたものは `thirdparty\bin\as63.exe`。
- Info-ZIP (UnZip 6.0、Zip 3.0) の元のソースは、`setup.bat` が
  `thirdparty\infozip` に取ってくる。もうあるなら、`unzip60` と `zip30` の
  あるフォルダを環境変数 `INFOZIP` に入れておく。
- `cmds\env.bat` を呼ぶと、上の順に探したツールが PATH に入る
  (個々のビルドを手で動かすとき)。

## 手順

```
cmds\all.bat
```

`all.bat` は次の 3 つを順に行う。`cmds\all.bat build` のように、
1 つだけ選べる。

| 段階  | スクリプト  | すること                                   |
|-------|-------------|--------------------------------------------|
| setup | `setup.bat` | 外のソースとツールをそろえる               |
| build | `build.bat` | ツール、DOS、ディスクイメージを作る        |
| dist  | `dist.bat`  | ディスクイメージを `dist\fm11bs\` に集める |

配るための 7z は `cmds\package.bat` (`cmds\all.bat package` でも同じ) が作る。
`dist\fm11bs\` のイメージと `cmds\` のツールに説明の文書を足して、
`package\` に置く。

| 7z                     | 中身                                                 |
|------------------------|------------------------------------------------------|
| `fm11bs-msdos4.7z`     | MS-DOS 4.0 のイメージ、`README.md`、`MANUAL.md`      |
| `fm11bs-edrdos.7z`     | EDR-DOS のイメージ、`README.md`                      |
| `fm-7-11-misc-cmds.7z` | `cmds\` の Windows 用のツール、DOS 用の dskimg、説明 |

- 7z は Windows 付属の `tar.exe` で作る。
- イメージの 7z に入れるのは、2HD の `xtdv` `wddv` `base` `dwbt` と
  2D の `base` `bas2` `dwbt` の d77。`*.img` は入れない。
- イメージの 7z の `README.md` は、`doc\package\` の同じ名前の md。
- `fm-7-11-misc-cmds.7z` の中身は、先に `dist\fm-7-11-misc-cmds\` に集める。
- DOS 用の dskimg は、`tools\dskimg\bin\` の `FM11` `PC98` `PCAT` を
  同じ名前のフォルダで入れる。
- `fm-7-11-misc-cmds.7z` に入れる説明は、元のフォルダの `README.md` の隣に
  ある `README_dist.md` を写す。`tools\README_dist.md` は `README.md`、
  `tools\フォルダ名\README_dist.md` は `フォルダ名.md` の名前になる。
  7z を使う人だけに向けて書く。
  使い方を変えたときは、隣の `README.md` と両方を直す。
- ライセンス名は各 md に 1 行で書き、ライセンス文は `tools\LICENSE` の
  1 つにまとめる。`tools\LICENSE` はそのままの名前で入れる。

### setup

このリポジトリに入っていないソースを clone し、上のツールをそろえる。

| 置き場所                       | 中身                                                 |
|--------------------------------|------------------------------------------------------|
| `86\MS-DOS`                    | MS-DOS 4.0 の FM-11 版 (tenk-a/MS-DOS の `fm11`)     |
| `86\edrdos`                    | EDR-DOS の FM-11 版 (tenk-a/edrdos の `fm11`)        |
| `86\VZEditor`                  | VZ Editor (vcraftjp/VZEditor)                        |
| `tools\kkdic\thirdparty\canna` | kkfep の辞書の元 (canna の pubdic)                   |
| `thirdparty\`                  | NASM、Open Watcom v2、JWasm、as63、Info-ZIP のソース |

### build

次の順に作る。

1. ホスト側のツール: `tools\mkdwdisk`、`tools\imgtod77`、
   `tools\msdosImg2file`、`tools\os9img2file`、
   `tools\drivewire-svr` (DriveWire のホスト)、`tools\kkdic` (辞書も)、
   `tools\dskimg` (FM-11、PC-98、PC/AT、Windows 用)。
   できた `.exe` は `cmds\` に集まる (`tools\init.bat`)。
2. `86\fm11bios`、`machine\fm-11\romsave`、`86\infozip`、`86\kkfep`。
3. MS-DOS 4.0 本体、Shift-JIS 対応の MSDOS.SYS と COMMAND.COM、
   DOS を RAM の上端へ移せる IO.SYS、VZ Editor (DOSBox-X の中で、
   元の 16 ビットの MASM、LINK、NMAKE を動かす)。
4. MS-DOS 4.0 のディスクイメージ、EDR-DOS とそのディスクイメージ。

### できるもの

- `86\MS-DOS\v4.0-FM11\diskimage\` の `md*.d77`、`md11dwhd.img`
- `86\edrdos\fm11\diskimage\` の `ed*.d77`、`ed11dwhd.img`
- 名前の決まりは `doc/diskimage.md`、中身は各 `diskimage/README.md`。

## 個々のビルド

| フォルダ                | スクリプト            | 文書                               |
|-------------------------|-----------------------|------------------------------------|
| `86\fm11bios`           | `bld\build.bat`       | `86/fm11bios/doc/build.md`         |
| `86\MS-DOS\v4.0-FM11`   | `cmds\mkdisks.ps1` 他 | `86/MS-DOS/v4.0-FM11/doc/build.md` |
| `86\edrdos\fm11`        | `cmds\build.bat`      | `86/edrdos/fm11/doc/build.md`      |
| `86\VZ-Misc`            | `bld\build.ps1`       | `86/VZ-Misc/README.md`             |
| `86\kkfep`              | `bld\build.bat`       | `86/kkfep/doc/build.md`            |
| `86\infozip`            | `bld\build.bat`       | `86/infozip/doc/build.md`          |
| `machine\fm-11\romsave` | `bld\build_dos.bat`   | `machine/fm-11/romsave/README.md`  |
| `tools\kkdic`           | `bld\build.bat`       | `tools/kkdic/README.md`            |
| `tools\dskimg`          | `bld\build.bat FM11`  | `tools/dskimg/README.md`           |
| `tools\drivewire-svr`   | `bld\build.bat`       | `tools/drivewire-svr/README.md`    |
