# ビルド (FM-11: MS-DOS 4.0 / EDR-DOS)

NitrOS-9 の作り方は [build_nitros9.md](build_nitros9.md)。

FM-11 用の MS-DOS 4.0 と EDR-DOS のディスクイメージを、
ソースから作る手順。Windows だけで行う。

## 要るツール

| ツール               | 使う所                                         |
|----------------------|------------------------------------------------|
| Git for Windows      | ソースの取得、EDR-DOS の版の文字列             |
| PowerShell           | `*.ps1` (Windows に付属)                       |
| DOSBox-X             | MS-DOS 4.0 本体、VZ Editor のビルド            |
| MinGW-w64 (gcc、g++) | ホスト側のツール (`mkfm11dos` `dskcnv` など)   |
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
- Open Watcom v2 は、PATH の `wcl`、環境変数 `WATCOM` のフォルダ、
  `thirdparty\watcom` の順に探す。
- Info-ZIP (UnZip 6.0、Zip 3.0) のソースは `setup.bat` が
  `thirdparty\infozip` に取ってくる。もうあるなら、`unzip60` と `zip30` の
  あるフォルダを環境変数 `INFOZIP` に入れておく。
- 個々のビルドを手で動かすときは、`cmds\env.bat` を呼ぶとツールが PATH に入る。

## 手順

```
cmds\all.bat
```

次の 3 つを順に行う。`cmds\all.bat build` のように 1 つだけ選べる。

| 段階  | スクリプト  | すること                                   |
|-------|-------------|--------------------------------------------|
| setup | `setup.bat` | 外のソースとツールをそろえる               |
| build | `build.bat` | ツール、DOS、ディスクイメージを作る        |
| dist  | `dist.bat`  | ディスクイメージを `dist\fm11bs\` に集める |

### setup

次のものを取ってくる。

| 置き場所                       | 中身                                                 |
|--------------------------------|------------------------------------------------------|
| `86\MS-DOS`                    | MS-DOS 4.0 の FM-11 版 (tenk-a/MS-DOS の `fm11`)     |
| `86\edrdos`                    | EDR-DOS の FM-11 版 (tenk-a/edrdos の `fm11`)        |
| `86\VZEditor`                  | VZ Editor (vcraftjp/VZEditor)                        |
| `tools\kkdic\thirdparty\canna` | kkfep の辞書の元 (canna の pubdic)                   |
| `thirdparty\`                  | NASM、Open Watcom v2、JWasm、as63、Info-ZIP のソース |

### build

次の順に作る。

1. ホスト側のツール: `tools\dskcnv`、
   `tools\drivewire-svr` (DriveWire のホスト)、`tools\kkdic` (辞書も)、
   `tools\dskimg` (FM-11、PC-98、PC/AT、Windows 用)。
   できた `.exe` は `cmds\` に集まる (`tools\init.bat`)。
2. `86\fm11bios`、`machine\fm-11\romsave`、`86\infozip`、`86\kkfep`。
3. MS-DOS 4.0 本体、Shift-JIS 対応の MSDOS.SYS と COMMAND.COM、
   DOS を RAM の上端へ移せる IO.SYS、VZ Editor (DOSBox-X の中で、
   元の 16 ビットの MASM、LINK、NMAKE を動かす)。
4. MS-DOS 4.0 のディスクイメージ、EDR-DOS とそのディスクイメージ。

### できるもの

- `86\MS-DOS\v4.0-FM11\diskimage\` の `md*.d77`、`md11_hdd.img`
- `86\edrdos\fm11\diskimage\` の `ed*.d77`、`ed11_hdd.img`
- 名前の読み方は `doc/diskimage.md`、中身は各 `diskimage/README.md`。

## 個々のビルド

| フォルダ                | スクリプト            | 文書                                 |
|-------------------------|-----------------------|--------------------------------------|
| `86\fm11bios`           | `bld\build.bat`       | `86/fm11bios/doc/build.md`           |
| `86\MS-DOS\v4.0-FM11`   | `cmds\mkdisks.ps1` 他 | `86/MS-DOS/v4.0-FM11/doc/build.md`   |
| `86\edrdos\fm11`        | `cmds\build.bat`      | `86/edrdos/fm11/doc/build.md`        |
| `86\VZ-Misc`            | `bld\build.ps1`       | `86/VZ-Misc/README.md`               |
| `86\kkfep`              | `bld\build.bat`       | `86/kkfep/doc/build.md`              |
| `86\infozip`            | `bld\build.bat`       | `86/infozip/doc/build.md`            |
| `machine\fm-11\romsave` | `bld\build_dos.bat`   | `machine/fm-11/romsave/doc/build.md` |
| `tools\kkdic`           | `bld\build.bat`       | `tools/kkdic/doc/build.md`           |
| `tools\dskimg`          | `bld\build.bat FM11`  | `tools/dskimg/doc/build.md`          |
| `tools\drivewire-svr`   | `bld\build.bat`       | `tools/drivewire-svr/doc/build.md`   |
