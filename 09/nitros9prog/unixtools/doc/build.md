# unixtools のビルド

Linux か WSL で行う。

## 要るもの

| もの              | 用途                                                    |
|-------------------|---------------------------------------------------------|
| make              | ビルドの手順                                            |
| [as63]            | アセンブル                                              |
| NitrOS-9 のソース | 定義 (`defs/`)。[tenk-a/nitros9] のブランチ `fm711l3s1` |

[as63]: https://github.com/tenk-a/as63
[tenk-a/nitros9]: https://github.com/tenk-a/nitros9

## 手順

```
cd unixtools/bld
make NITROS9=/path/to/nitros9
```

`bin/` にコマンドと `man` ができる。マニュアルは `src/man/` のまま使う。

| 変数        | 意味                    | 既定                        |
|-------------|-------------------------|-----------------------------|
| `NITROS9`   | NitrOS-9 のソースの場所 | `$RETROWSL/09/NitrOS9`      |
| `AS63`      | as63                    | `as63`                      |
| `BIN`       | できたものの場所        | `bin`                       |
| `BUILD`     | リストとログの場所      | `build`                     |
| `RETROROOT` | このリポジトリの根      | `Makefile` の場所から求める |
| `RETROWSL`  | WSL 側の根              | `~/proj/` + 根の名前        |

## 入れ方

`bin/` のものを実行ディレクトリ (`/DD/CMDS` など) に写し、実行の属性を付ける。
`man` を使うときは `src/man/` のものを `/DD/usr/share/man` に写す。
