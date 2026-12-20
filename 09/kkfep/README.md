# tkkfep

[9dOS Project 版の NitrOS-9](https://github.com/tenk-a/nitros9) 用の、
軽いかな漢字変換。  
ローマ字かカナキーで読みを入れ、SPACE で変換する。
確定した文字 (Shift_JIS) は、キー入力としてプログラムに渡る。

FM-11 と FM77AV の Level 2、漢字 ROM のある FM-7 の Level 1 で使える。  
Level 2 では、文節の区切りと活用を調べる大きい版の `kkfep` に差し替えられる。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 使い方

```
tkkfep [-o] /dd/sys/tkkdic.dic </term &
```

`-o` を付けると、変換を入にして始める。
やめるときは `procs` で番号を調べて `kill` する。

Level 2 のディスクでは、`/dd/startup` から起動している。
`kkfep` にするときは、この行を `kkfep /dd/sys/kkdic.dic </term &` に替える。

| キー      | 読みを入れているとき     | 変換しているとき      |
|-----------|--------------------------|-----------------------|
| PF10      | 入 / 切 (読みが無いとき) |                       |
| SPACE、↓ | 変換                     | 次の候補              |
| ↑        |                          | 前の候補              |
| ← →     |                          | 文節を縮める / 伸ばす |
| ENTER     | かなのまま確定           | 先頭の文節を確定      |
| BS、ESC   | 消す                     | 読みに戻る            |
| PF6       | ひらがな                 | ひらがな              |
| PF7       | カタカナ                 | カタカナ              |

読みの先頭から、辞書にある一番長い読みを 1 文節にする。
残りは続けて SPACE で変換する。
選んだ候補は、`tkkfep` が動いている間は次から先に出る。

## 辞書

[tools/kkdic](../../tools/kkdic) が作る。

| `tkkfep` 用        | `kkfep` 用       | 大きさ    |
|--------------------|------------------|-----------|
| `TKKDIC.DIC`       | `KKDIC.DIC`      | 約 290KB  |
| `TKKD128.DIC` ほか | `KKD128.DIC`ほか | 32〜128KB |

ビルドは [doc/build.md](doc/build.md)、
しくみは [doc/tec_memo.md](doc/tec_memo.md)、
MS-DOS 版は [86/kkfep](../../86/kkfep/README.md)。

## ライセンス

- プログラム: zlib License ([LICENSE](LICENSE))
- 辞書: 元にした pubdic+ の許諾に従う (`KKDIC.TXT`、`TKKDIC.TXT`)
