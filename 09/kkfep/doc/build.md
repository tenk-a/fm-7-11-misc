# tkkfep / kkfep のビルド

Linux (WSL) で作る。

## 要るもの

- make、cc、iconv
- [lwtools](http://www.lwtools.ca/) (`lwasm`)
- [as63](https://github.com/tenk-a/as63) のソース
- NitrOS-9 のソース
  ([tenk-a/nitros9](https://github.com/tenk-a/nitros9) の `fm711l3s1`)
- 辞書の元の Canna (`tools/kkdic/thirdparty/canna`)

## 手順

```
cd src
make NOS9=$HOME/nitros9 AS63SRC=$HOME/as63/src
```

| 変数      | 中身                             |
|-----------|----------------------------------|
| `NOS9`    | NitrOS-9 のソースのフォルダ      |
| `AS63SRC` | as63 のソース (`*.c`) のフォルダ |

省くと、`NOS9` はこのツリーの `09/NitrOS9`、
`AS63SRC` は `thirdparty/as63/src` を使う。

できるもの (`bin/`):

| ファイル    | 中身                         |
|-------------|------------------------------|
| `tkkfep`    | NitrOS-9 のモジュール        |
| `tkk.bin`   | tkkfep の変換の核 (位置独立) |
| `kkfep`     | NitrOS-9 のモジュール        |
| `kkeng.bin` | kkfep の変換の核 (位置独立)  |

- 辞書と、核に取り込む表 (`build/kktab.inc` `build/tkktab.inc`) は、
  `tools/kkdic` のツールが作る。
- 核は as63、NitrOS-9 のモジュールは lwasm でアセンブルする。

## ソース

| ファイル         | 中身                              |
|------------------|-----------------------------------|
| `src/kkfep.asm`  | NitrOS-9 のプロセス kkfep         |
| `src/kkeng.asm`  | kkfep の核                        |
| `src/kkdat.inc`  | kkfep の核の作業域 (つなぎも使う) |
| `src/tkkfep.asm` | NitrOS-9 のプロセス tkkfep        |
| `src/tkk.asm`    | tkkfep の核                       |
| `src/tkkdat.inc` | tkkfep の核の作業域               |
