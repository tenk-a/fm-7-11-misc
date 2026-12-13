# fm-7-11-misc

FM-7 系 / FM-8 / FM-11 向けの雑多なプログラム群。  
OS の移植、そのためのツール、ディスクイメージをソースから作るスクリプトを置く。

実装や作業は、ほぼほぼ AI (主:Claude code、副:codex) 任せ。


## 移植や作成物

| 内容                                                          | バイナリ | ビルド環境     |
|---------------------------------------------------------------|----------|----------------|
| [MS-DOS 4.0 for FM-11](https://github.com/tenk-a/MS-DOS)      | [Release](https://github.com/tenk-a/MS-DOS/releases) | Windows        |
| [Enhanced DR-DOS for FM-11](https://github.com/tenk-a/edrdos) | [Release](https://github.com/tenk-a/edrdos/releases) | Windows        |
| [かな漢字変換](86/kkfep/README.md) for DOS                    | (各osに含) | Windows        |
| [各種ツール](https://github.com/tenk-a/fm-7-11-misc/tree/main/tools/README.md)  ディスクイメージの操作、DriveWire のホスト他 | [Release](https://github.com/tenk-a/fm-7-11-misc/releases) | Windows, Linux |


対象ごとの作り方は、下のそれぞれの節。

## 作る環境

開発は Windows を基本とし、対象 (OS、アプリ) によっては
WSL (Linux、Ubuntu) を使う。

- Windows 側: MS-DOS 関係、Windows 用のツール
- WSL 側: 6809 系の OS

## フォルダ

| フォルダ      | 中身                                               |
|---------------|----------------------------------------------------|
| `86\`         | 8088 向けのプログラム                              |
| `machine\`    | 機種ごとのプログラムと説明                         |
| `tools\`      | ホスト側 (Windows、Linux) で動くツール             |
| `cmds\`       | 作るためのスクリプトと、集めたツールの実行ファイル |
| `doc\`        | ビルドの説明、ディスクイメージの名前の決まり       |
| `thirdparty\` | setup が取ってきたツール                           |
| `dist\`       | 集めたディスクイメージ                             |

- ディスクイメージの名前の決まりは [doc/diskimage.md](doc/diskimage.md)。
- ツールの一覧は [tools/README.md](tools/README.md)。

## ホスト側のツール

`tools\` のツールは、対象のビルドの中で要るものが作られ、`cmds\` に集まる。
ツールだけを作るときは次のスクリプト。

| スクリプト           | すること                                       |
|----------------------|------------------------------------------------|
| `tools\allbuild.bat` | `tools\` のツールを全部作って `cmds\` に集める |
| `tools\init.bat`     | できているツールを `cmds\` に集める            |

- MinGW-w64 (gcc、g++) と cmake を使う。
- Linux (WSL) では `tools/allbuild.sh` と `tools/init.sh`。

## FM-11 EX/BS (8088): MS-DOS 4.0 と EDR-DOS

FM-11 EX/BS (8088) 用の MS-DOS 4.0 と EDR-DOS のディスクイメージを、
ソースから作る。

### 作れるもの

| できるもの                                                | 場所           |
|-----------------------------------------------------------|----------------|
| MS-DOS 4.0 のディスクイメージ (`md*.d77`、`md11dwhd.img`) | `dist\fm11bs\` |
| EDR-DOS のディスクイメージ (`ed*.d77`、`ed11dwhd.img`)    | `dist\fm11bs\` |
| Windows 用のツール (`*.exe`)                              | `cmds\`        |

- ディスクイメージは d77 形式。
- 中身と使い方は、setup の後にできる次の文書。
  - MS-DOS 4.0: `86\MS-DOS\v4.0-FM11` の `README.md`、`MANUAL.md`、
    `diskimage\README.md`
  - EDR-DOS: `86\edrdos\fm11` の `README.md`、`diskimage\README.md`

### 用意しておくもの

Windows 10 以降 (64 ビット) と、次の 3 つ。

| ソフト               | 使う所                               |
|----------------------|--------------------------------------|
| Git for Windows      | ソースの取得                         |
| DOSBox-X             | MS-DOS 4.0 本体と VZ Editor のビルド |
| MinGW-w64 (gcc、g++) | Windows 用のツールのビルド           |

- DOSBox-X は `dosbox-x.exe` を PATH に置くか、
  その場所を環境変数 `FM711MISC_DOSBOX` に入れる。
- MinGW-w64 は `gcc.exe` のあるフォルダを PATH に置くか、
  環境変数 `FM711MISC_MINGW` に入れる。
- 環境変数は `cmds\config.bat` に書いておける (`set 名前=値` の並び)。

ほかに要るもの (NASM、Open Watcom v2、JWasm、as63、外のソース) は、
下の setup が取ってくる。

### 手順

1. 上の 3 つを入れる。
2. このリポジトリを好きなフォルダに置く。
3. コマンドプロンプトで、そのフォルダから次を動かす。
   ```
   cmds\all.bat
   ```
4. `dist\fm11bs\` にディスクイメージができる。

- setup はネットワークからソースとツールを取ってくる。
- ビルドの間、DOSBox-X の窓が何度か開いて閉じる。
- やり直すときも同じ。もうあるものは取ってこない。

### setup が置くもの

すべてこのフォルダの中に置く。  
Windows へのインストール (PATH やレジストリの変更) はしない。  
消すときは、そのフォルダを消す。

| 置き場所                       | 中身                                                   | 取ってくる所 (GitHub ほか) |
|--------------------------------|--------------------------------------------------------|----------------------------|
| `86\MS-DOS`                    | MS-DOS 4.0 の FM-11 版                                 | tenk-a/MS-DOS の `fm11`    |
| `86\edrdos`                    | EDR-DOS の FM-11 版                                    | tenk-a/edrdos の `fm11`    |
| `86\VZEditor`                  | VZ Editor                                              | vcraftjp/VZEditor          |
| `tools\kkdic\thirdparty\canna` | かな漢字変換の辞書の元 (pubdic+)                       | canna-input/canna          |
| `thirdparty\watcom`            | Open Watcom v2                                         | open-watcom/open-watcom-v2 |
| `thirdparty\nasm`              | NASM 2.16.03                                           | nasm.us                    |
| `thirdparty\bin\jwasm.exe`     | JWasm (ソースから gcc で作る)                          | Baron-von-Riedesel/JWasm   |
| `thirdparty\bin\as63.exe`      | as63 (6809 / 6309 のアセンブラ。ソースから gcc で作る) | tenk-a/as63                |
| `thirdparty\infozip`           | Info-ZIP の UnZip 6.0、Zip 3.0 のソース                | LuaDist/unzip、LuaDist/zip |

- NASM と Open Watcom v2 は、PATH にもうあればそれを使い、取ってこない。
- 取ってきたアーカイブは `thirdparty\dl` に残る。

### スクリプト

| スクリプト        | すること                                             |
|-------------------|------------------------------------------------------|
| `cmds\all.bat`    | 下の setup、build、dist を順に行う                   |
| `cmds\setup.bat`  | 外のソースとツールをそろえる                         |
| `cmds\build.bat`  | ツール、DOS、ディスクイメージを作る                  |
| `cmds\dist.bat`   | ディスクイメージを `dist\fm11bs\` に集める           |
| `cmds\env.bat`    | ビルドに使うツールを PATH に入れる                   |
| `cmds\config.bat` | 環境変数を書いておく所 (setup と build が最初に呼ぶ) |

- `cmds\all.bat build` のように、段階を選べる (`setup` `build` `dist`)。
- 個々のフォルダだけを作り直すときは、`call cmds\env.bat` の後に
  そのフォルダのスクリプトを動かす。  
  一覧と詳しい説明は [doc/build.md](doc/build.md)。
- `cmds\build.bat` は、ディスクイメージに要るツールを cmake なしで作る。

### 関係するフォルダ

| フォルダ                | 中身                                                                |
|-------------------------|---------------------------------------------------------------------|
| `86\fm11bios`           | 起動部、IBM PC の ROM BIOS の代わりをする常駐部、FM-11 用のコマンド |
| `86\kkfep`              | MS-DOS / EDR-DOS 用の軽いかな漢字変換 FEP                           |
| `86\infozip`            | Info-ZIP の ZIP、UNZIP を MS-DOS 用に作る                           |
| `86\VZ-Misc`            | VZ Editor を作ってディスクに入れるためのもの                        |
| `machine\fm-11\romsave` | FM-11 の実機の ROM をファイルに保存するツール                       |

## FM-11 エミュレータ

以下の FM-11 エミュレータをありがたく使わせていただいています。

| エミュレータ | 作者                                             |                                              |
|--------------|--------------------------------------------------|----------------------------------------------|
| FM11.exe     | Nanno-net MIYAZAKI 師匠作. 8088 対応             | [site](http://nanno.bf1.jp/)                 |
| XM⑪         | Ryu Takegami氏がxm7(PI.氏作)を元に作成. 6809のみ | [site](http://retropc.net/ryu/xm11/xm11.htm) |

## メモ

- 実物を持っていないので、FM-11 に HDD があるということを失念… エミュ向思案TODO

## ライセンス

ライセンスはフォルダごとに違う。`LICENSE` のあるフォルダは、それに従う。

- `tools\` のツール: zlib License ([tools/LICENSE](tools/LICENSE))。
- `86\fm11bios`: zlib License
  ([86/fm11bios/LICENSE](86/fm11bios/LICENSE))。
- `86\kkfep`: zlib License。辞書は元にした辞書の許諾に従う。
- setup が取ってくるもの (MS-DOS 4.0、EDR-DOS、VZ Editor、Info-ZIP ほか) は、
  それぞれのライセンス。
  ディスクイメージには、入れたもののライセンス文が入っている。
