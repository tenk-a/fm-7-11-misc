# ビルド: NitrOS-9 / nitrosix9 (仮)

Linux か WSL で行う。

## 要るもの

| ソフト                                                         | 使う所                     |
|----------------------------------------------------------------|----------------------------|
| git、make、gcc、g++、iconv                                     | ソースの取得、ツールを作る |
| [LWTOOLS](http://www.lwtools.ca/) (`lwasm` ほか)               | NitrOS-9 のアセンブル      |
| [ToolShed](https://github.com/nitros9project/toolshed) (`os9`) | ディスクイメージを作る     |

これらは自分で入れておく。

## 手順

```
sh cmds/nitros9.sh
```

`setup` `build` `nitrosix9` `dist` を順に行う。
`sh cmds/nitros9.sh build` のように 1 つだけ選べる。

| 段階        | すること                                                     |
|-------------|--------------------------------------------------------------|
| `setup`     | NitrOS-9 と辞書の元と as63 のソースを取ってくる。as63 を作る |
| `build`     | ツール、足すプログラム、代替 ROM、ディスクイメージを作る     |
| `nitrosix9` | nitrosix9 (仮) のディスクイメージを作る                      |
| `dist`      | できたイメージを `dist/` の機種のフォルダに集める            |
| `package`   | 配るための 7z を `package/` に作る (`bsdtar` か `7z` が要る) |

7z は `fm7-nitros9` `fm11ad-nitros9` `mb-s1-nitros9` の 3 つ。
`package:fm7-nitros9` のように 1 つだけも作れる。
置き場所は環境変数 `FM711MISC_PACKAGE` で変えられる。

一部のディスクだけを作るときは、`NAMES` に名前を並べる。

```
NAMES="ni11mix ni20mix" sh cmds/nitros9.sh build dist
```

### setup が取ってくるもの

| 置き場所                       | 中身                                              |
|--------------------------------|---------------------------------------------------|
| `09/NitrOS9`                   | NitrOS-9 の移植版 (tenk-a/nitros9 の `fm711l3s1`) |
| `tools/kkdic/thirdparty/canna` | かな漢字変換の辞書の元 (canna の pubdic)          |
| `thirdparty/as63`              | as63 (6809 / 6309 のアセンブラ)                   |

NitrOS-9 を別の所に置くときは、その場所を環境変数 `NITROS9` に入れる。

### できるもの

| フォルダ      | 中身                                            |
|---------------|-------------------------------------------------|
| `dist/fm7`    | FM-7 / FM77AV (`ni77*` `ni7a*` `ni20*` `nx20*`) |
| `dist/fm11ad` | FM-11 (`ni10*` `ni11*` `nx11*`)                 |
| `dist/mb-s1`  | MB-S1 (`nis1*` `nxs1*`)、BML3 (`nil3*`)         |

名前の決まりは [diskimage.md](diskimage.md)、
使い方は [package/](package/) の `*-nitros9.md`。

## 個々のビルド

| フォルダ               | 中身                             | 文書                                |
|------------------------|----------------------------------|-------------------------------------|
| `09/NitrOS9`           | OS、ドライバ、ディスクイメージ   | `recipes/fmdist/README.md`          |
| `09/nitros9prog`       | UNIX 風のコマンド                | `09/nitros9prog/README.md`          |
| `09/nitrosix9`         | UNIX 風の NitrOS-9 のイメージ    | `09/nitrosix9/doc/build.md`         |
| `09/kkfep`             | かな漢字変換 `tkkfep` `kkfep`    | `09/kkfep/doc/build.md`             |
| `machine/mb-s1/altrom` | MB-S1 と BML3 の起動用の代替 ROM | `machine/mb-s1/altrom/doc/build.md` |
| `tools/kkdic`          | かな漢字変換の辞書               | `tools/kkdic/doc/build.md`          |
| `tools/d77img`         | D77 形式への変換                 | `tools/d77img/doc/build.md`         |
