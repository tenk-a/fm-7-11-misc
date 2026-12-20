# fm-7-11-misc

FM-7 系 / FM-11 向けの雑多なプログラム群。  
OS の移植やツール類等です。

実装や作業は、ほぼほぼ AI (主:Claude code、副:codex) 任せ。


## 移植や作成物

| 内容                                                                             | 対応機種                 | バイナリ                                                   | ビルド環境     |
|----------------------------------------------------------------------------------|--------------------------|------------------------------------------------------------|----------------|
| [NitrOS-9](https://github.com/tenk-a/nitros9) [(ビルド)](doc/build_nitros9.md)   | FM-7 系、FM-11、S1、BML3 | [Release](https://github.com/tenk-a/nitros9/releases)      | [Linux (WSL)   |
| [MS-DOS 4.0](https://github.com/tenk-a/MS-DOS)                                   | FM-11                    | [Release](https://github.com/tenk-a/MS-DOS/releases)       | Windows        |
| [Enhanced DR-DOS](https://github.com/tenk-a/edrdos)                              | FM-11                    | [Release](https://github.com/tenk-a/edrdos/releases)       | Windows        |
| [かな漢字変換 (DOS)](86/kkfep/README.md)                                         | FM-11、PC-98、PC/AT      | (各osに含)                                                 | Windows        |
| [各種ツール](https://github.com/tenk-a/fm-7-11-misc/tree/main/tools/README.md)   | Windows、Linux、DOS      | [Release](https://github.com/tenk-a/fm-7-11-misc/releases) | Windows, Linux |


## フロッピーディスク・イメージ

移植した各 OS の Release ページに生成したフロッピーディスク・イメージ(d77)を一応置いています。  

とりあえず エミュレータで使えると思います。（S1 BML3 はエミュ専用）

実機イメージ書き込みは、PC98 で 5インチ・3.55インチの 2DD・2HD、FM-11 で 5インチ 2D・2HD が可能です(のハズ)。  
(2D関係は未確認。 一応 PCAT 用ツールも用意してますが未確認)

また Windows で 3モード対応の USB-FDD があれば、MS-DOSフォーマットの NitrOS9 インストーラディスクを作ることで、
FM77AV20 以降の実機で NitrOS9 の 3.5 インチ 2DD ディスクを作ることができます。  
※ USB-FDD は 256バイトセクタでのディスク書込を行えないため一手間。

このリポジトリにある dskimg_w を使って
```
dskimg_w  ディスクイメージ.d77  ドライブ:
dskimg_w  ni20l2mx.d77 b:
```

のようにディスクイメージを書き込みます。 
書込先のフォーマットが違えば、フォーマットしながら書き込みますが、
明示的にフォーマットしたい場合は --format オプションを追加。


## 作る環境

開発は基本 Windows、対象によっては WSL (Linux、Ubuntu) を使う。

- Windows 側: MS-DOS 関係、Windows 用のツール
- WSL 側: 6809 系の OS

## フォルダ

| フォルダ      | 中身                                       |
|---------------|--------------------------------------------|
| `09/`         | 6809 プログラム                            |
| `86/`         | 8088 プログラム                            |
| `machine/`    | 機種ごとのプログラム等                     |
| `tools/`      | ホスト側 (Windows、Linux) で動くツール     |
| `cmds/`       | スクリプト（バッチ）やツールの実行ファイル |
| `doc/`        | ドキュメント類                             |
| `thirdparty/` | 外部 ツールやライブラリ                    |
| `dist/`       | ディスクイメージ置き場                     |

- ツールの一覧は [tools/README.md](tools/README.md)。
- ディスクイメージは MSDOS での書込を考慮し 8.3 形式.
  名前のルールは [doc/diskimage.md](doc/diskimage.md)。

## ホスト側ツール

`tools/` のツールは、対象のビルドの中で要るものが作られ、`cmds/` に入れる。  
ツールだけを作るときは次のスクリプト。

| スクリプト           | すること                                       |
|----------------------|------------------------------------------------|
| `tools/allbuild.bat` | `tools/` のツールを全部作って `cmds/` に入れる |
| `tools/init.bat`     | できているツールを `cmds/` に入れる            |

- MinGW-w64 (gcc、g++)、 cmake 使用。
- Linux (WSL) では `tools/allbuild.sh` と `tools/init.sh`。

## NitrOS-9  (FM-7 系、FM-11、MB-S1、BML3)

OS-9 互換OSの NitrOS-9 の移植。  

| 機種                                                                 | ディスクイメージ                        | 使い方                                             |
|----------------------------------------------------------------------|-----------------------------------------|----------------------------------------------------|
| FM-7 / FM-77 (L1)、 FM77AV [2D]  / FM77AV20以降 [2DD] (L1,L2)        | `ni77*` `ni7a*` `ni20*` `ni40*` `ni4e*` | [fm7-nitros9.md](doc/package/fm7-nitros9.md)       |
| FM-11 (Level 1、2、6309 用の Level 2)                                | `ni10*` `ni11*`                         | [fm11ad-nitros9.md](doc/package/fm11ad-nitros9.md) |
| MB-S1、BML3 (Level 1。EmuB-S1 用)                                    | `nis1*` `nil3*`                         | [mb-s1-nitros9.md](doc/package/mb-s1-nitros9.md)   |
| nitrosix9(仮): FM-11、FM77AV20 以降、MB-S1 (OS-9 カード。EmuB-S1 用) | `nx11*` `nx20*` `nxs1*`                 | [nitrosix9](09/nitrosix9/README.md)                |

※ nitrosix9(仮) はコマンドやフォルダ構成を UNIX 風にしてみた
ディストリビューションのお試しです。


Linux か WSL に LWTOOLS と ToolShed を入れて、次を動かす。

```
sh cmds/nitros9.sh
```

ディスクイメージは `dist/` にできる。
詳しくは [doc/build_nitros9.md](doc/build_nitros9.md)。

### 関係するフォルダ

| フォルダ               | 中身                                                                           |
|------------------------|--------------------------------------------------------------------------------|
| `09/NitrOS9`           | NitrOS-9 の移植版 (setup が取ってくる)                                         |
| `09/nitros9prog`       | UNIX 風のシェルとコマンド                                                      |
| `09/nitrosix9`         | NitrOS9 のフォルダ構成やコマンドを UNIX 風にしたディストリビューションのお試し |
| `09/kkfep`             | かな漢字変換 `tkkfep`                                                          |
| `machine/mb-s1/altrom` | MB-S1 と BML3 の起動用の代替 ROM                                               |


## MS-DOS 4.0 / EDR-DOS (FM-11 EX/BS)

Windows 10 以降 (64 ビット) で、次の 3 つが入っている想定。

| ソフト               | 使う所                               |
|----------------------|--------------------------------------|
| Git for Windows      | ソースの取得                         |
| DOSBox-X             | MS-DOS 4.0 本体と VZ Editor のビルド |
| MinGW-w64 (gcc、g++) | Windows 用のツールのビルド           |

DOSBox-X と MinGW-w64 は PATH に置くか、`cmds/config.bat` に場所を書く。

```
set FM711MISC_DOSBOX=C:/DOSBox-X/dosbox-x.exe
set FM711MISC_MINGW=C:/mingw64/bin
```

コマンドプロンプトで次を動かします。

```
cmds/all.bat
```

ほかに要るソースとツールをこのフォルダの中に取ってきて、
ディスクイメージ (`md*.d77`、`ed*.d77`) を `dist/fm11bs/` に作ります。
途中で DOSBox-X の窓が何度か開きます。 
詳しくは [doc/build_msdos.md](doc/build_msdos.md)。

### 関係するフォルダ

| フォルダ                | 中身                                                              |
|-------------------------|-------------------------------------------------------------------|
| `86/fm11bios`           | 起動部、IBM PC の ROM BIOS の代わりをする常駐部、FM-11 用コマンド |
| `86/kkfep`              | MS-DOS / EDR-DOS 用の軽いかな漢字変換 FEP                         |
| `86/infozip`            | Info-ZIP の ZIP、UNZIP を MS-DOS 用に作る                         |
| `86/VZ-Misc`            | VZ Editor を作ってディスクに入れるためのもの                      |
| `machine/fm-11/romsave` | FM-11 の実機の ROM をファイルに保存するツール                     |

## エミュレータ

以下のエミュレータを使わせていただいています (ツール確認含む)。

| エミュレータ      | 機種                | 作者 補記                       |                                              |
|-------------------|---------------------|---------------------------------|----------------------------------------------|
| FM11.exe          | FM-11 6809/8088/Z80 | MIYAZAKI (Nanno-net) 氏         | [site](http://nanno.bf1.jp/)                 |
| XM7               | FM-7 系             | PI.氏/他                        | [site](http://retropc.net/ryu/xm7/)          |
| XM⑪              | FM-11 6809          | たけがみりう氏 (xm7 を元に作成) | [site](http://retropc.net/ryu/xm11/xm11.htm) |
| 77AVEMU           | FM-7 系             | captainys 氏                    | [site](https://github.com/captainys/77AVEMU) |
| EmuB-S1           | MB-S1、BML3         | Sasaji 氏                       | [site](https://github.com/bml3mk5/EmuB-S1)   |
| Neko Project 21/W | PC-98               | SimK 氏                         | [site](https://simk98.github.io/np21w/)      |
| DOSBox-X          | PC/AT、PC-98        | joncampbell123 氏/他            | [site](https://dosbox-x.com/)                |


## ライセンス

- こちらで用意したプログラム: zlib License
- かな漢字変換の辞書: 元の pubdic+ の許諾に従う
- NitrOS-9、MS-DOS 4.0、EDR-DOS、VZ Editor、Info-ZIP など:
  それぞれのライセンス


ロクに人間確認できていません...  
