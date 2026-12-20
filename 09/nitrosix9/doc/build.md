# nitrosix9 (仮) のビルド

Linux か WSL で行う。NitrOS-9 のソースは別に用意して、場所を教える。
`sh` と UNIX のコマンドは隣の `nitros9prog` から、
かな漢字変換 `tkkfep` と `kkfep` は `09/kkfep` からビルドして取り込む。

## 要るもの

| もの               | 用途                                                    |
|--------------------|---------------------------------------------------------|
| git、make、C / C++ | ビルドの手順とホスト側のツール                          |
| [as63]             | unixtools、`sysgo`、`tkkfep`、`kkfep` のアセンブル      |
| [LWTOOLS]          | NitrOS-9 のアセンブル (`lwasm` `lwlink` `lwar`)         |
| [ToolShed]         | OS-9 のディスクイメージ (`os9`)                         |
| `tools/d77img`     | d77 への変換 (このリポジトリのもの。無ければ自動で作る) |
| `09/nitros9prog`   | unixtools のソース (このリポジトリのもの)               |
| `09/kkfep`         | かな漢字変換 `tkkfep` `kkfep` のソース (同上)           |
| `tools/kkdic`      | かな漢字の辞書とそれを作るツール (同上)                 |
| NitrOS-9 のソース  | [tenk-a/nitros9] のブランチ `fm711l3s1`                 |

[as63]: https://github.com/tenk-a/as63
[LWTOOLS]: http://www.lwtools.ca/
[ToolShed]: https://github.com/nitros9project/toolshed
[tenk-a/nitros9]: https://github.com/tenk-a/nitros9

ディスクを作るには、FM-11、FM77AV、MB-S1 への移植が入った上のブランチが要る。
かな漢字の辞書は `tools/kkdic/thirdparty/canna` (git の submodule) から
作るので、`git submodule update --init` で取っておく。
`tkkfep` と `kkfep` を作るための as63 のソースの場所は `AS63SRC` で教える
(`../../kkfep/doc/build.md`)。

## 手順

```
git clone -b fm711l3s1 https://github.com/tenk-a/nitros9.git
cd nitrosix9/bld
make NITROS9=/path/to/nitros9
```

`bin/` にイメージ `nx11mix.d77`、`nx20mix.d77`、`nxs1mix.d77` と、
その中身を写したフォルダ `nx11mix/`、`nx20mix/`、`nxs1mix/` ができる。
イメージはこのフォルダから作る (OS9Boot は別に置く)。

| 命令         | できるもの                                                         |
|--------------|--------------------------------------------------------------------|
| `make`       | `bin/` の `nx11mix.d77` `nx20mix.d77` `nxs1mix.d77` とそのフォルダ |
| `make trees` | `bin/` のフォルダ `nx11mix/` `nx20mix/` `nxs1mix/` だけ            |
| `make progs` | unixtools (`build/unixtools/`)                                     |

| 変数          | 意味                            | 既定                        |
|---------------|---------------------------------|-----------------------------|
| `NITROS9`     | NitrOS-9 のソースの場所         | `$RETROWSL/09/NitrOS9`      |
| `NITROS9REV`  | 使う版 (コミットやブランチ)     | `HEAD`                      |
| `NITROS9PROG` | nitros9prog の場所              | `../nitros9prog`            |
| `KKFEP`       | `tkkfep` `kkfep` のソースの場所 | `../kkfep`                  |
| `KKDIC`       | 辞書の場所                      | `tools/kkdic/bin`           |
| `AS63`        | as63                            | `as63`                      |
| `BUILD`       | 中間物の場所                    | `build`                     |
| `RETROROOT`   | このリポジトリの根              | `Makefile` の場所から求める |
| `RETROWSL`    | WSL 側の根                      | `~/proj/` + 根の名前        |

## 取り込むもの

| ディスクの場所                                        | 元                                                                    |
|-------------------------------------------------------|-----------------------------------------------------------------------|
| `/bin`                                                | unixtools のコマンドと `man`、`tkkfep`、`kkfep`、NitrOS-9 のコマンド  |
| `/usr/share/man`                                      | unixtools の `src/man/`、`errors` (NitrOS-9 の `errmsg` から)         |
| `/sys/errmsg`                                         | NitrOS-9 の `level1/sys/errmsg` (行末を CR に)                        |
| `/sys/inetd.conf`                                     | NitrOS-9 の `level1/sys/inetd.conf`                                   |
| `/sys/tkkdic.*` `/sys/kkdic.*` `/sys/kkfep.txt`       | `tools/kkdic` の辞書とその条件、`kkfep` の `LICENSE` (MB-S1 には無い) |
| `/hd` (FM-11)                                         | ハードディスク用の IPL、カーネル、OS9Boot (NitrOS-9 のソースから)     |
| `/hd/install` (FM-11)                                 | nitrosix9 の `src/fm11/`                                              |
| `/sysgo`、`/etc`、`/README`、`/README.en`、`/LICENSE` | nitrosix9 の `src/`                                                   |
| `OS9Boot`                                             | NitrOS-9 のレシピ                                                     |

実行の属性は場所で決める (`bin/` `etc/` `sysgo` が実行、ほかは文書)。

## NitrOS-9 の扱い

`NITROS9` のフォルダには書き込まない。
版ごとに `build/nitros9-版/` へ取り出し (`git clone --shared`)、
そこでビルドする。unixtools もその版の定義でアセンブルする。
git でないフォルダのときは丸ごと写す (`build/nitros9-copy/`)。
その場合、元を変えたら `build/nitros9-copy/` を消してから作り直す。

作り直したいときは `build/` と `bin/` を消す。
