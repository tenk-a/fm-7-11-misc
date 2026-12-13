# kkdic のビルド

Windows (MinGW-w64 の gcc を PATH に置く):

```
bld\build.bat # bin\mkkkdic.exe kkref.exe tkkref.exe kkgen.exe と辞書
```

Linux (make、cc、iconv):

```
cd src
make          # ../bin/mkkkdic kkref tkkref kkgen
make dic      # ../bin/KKDIC.DIC (300KB 以下) KKD128.DIC KKD96.DIC KKD64.DIC
              # KKD32.DIC KKDIC.TXT KKDMAX.DIC KKDMAX.TXT
              # TKKDIC.DIC (300KB 以下) TKKD128.DIC TKKD64.DIC TKKD32.DIC
              # TKKDMAX.DIC TKKDIC.TXT
make test     # tests/conv.txt のキー列と期待する確定 (UTF-8) を比べる
```

- 元辞書は `thirdparty/canna/dic/ideo/pubdic/*.p`。
  `thirdparty/canna` は Canna (https://github.com/canna-input/canna) の
  サブモジュールで、タグ `release-3.7p3` に固定してある。
  `git submodule update --init` で取る。
  `KKDIC.TXT` はその `COPYRIGHT` を Shift_JIS・CRLF にしたもので、
  KKDIC.DIC と一緒に配る。
- `KKDMAX.DIC` は pubdic+ で作れる一番大きい辞書。
  pubdic+ を落とさず全部と `kkadd.txt` (307,200 バイト、298 ブロック、
  読み 27,098、候補 39,893、第 1 水準)。`KKDMAX.TXT` は KKDIC.TXT と同じ文。
- tkkfep の辞書 (`-t`、TKK1): 256 バイトのブロック、
  品詞と頻度を持たない (同じ字の候補は 1 つ)。
  1 つの読みは 1 ブロックに収まるまで。
  `TKKDIC.TXT` は KKDIC.TXT と同じ文。

  | 辞書        | バイト  | 読み   | 候補   |
  |-------------|---------|--------|--------|
  | TKKDMAX.DIC | 312,064 | 27,098 | 39,469 |
  | TKKDIC.DIC  | 299,776 | 26,351 | 37,644 |
  | TKKD128.DIC | 131,072 | 12,369 | 17,223 |
  | TKKD64.DIC  | 65,536  | 6,433  | 8,481  |
  | TKKD32.DIC  | 32,768  | 3,317  | 4,167  |

- `dic/kkadd.txt` は足りない語を足す表 (pubdic+ と同じ形、UTF-8)。

## ファイル

    src/kkdic.h     辞書の形、かなのコード、活用の種類
    src/kktab.c     ローマ字・付属語・活用語尾・カナキーの表
                    (テキストの定義から作る)
    src/kkcode.c    かな・Shift_JIS・JIS の変換
    src/kkeng.c     変換エンジン (kkeng.h)。86/kkfep/src/kkeng.asm は同じ手順
    src/mkkkdic.c   辞書作り
    src/tkk.c       tkk の変換エンジンと TKK1 の辞書の引き方 (tkk.h)。
                    表は tkk_tab_init がバイト列に組み、6809 版と同じものを引く
    src/kkref.c     キー列を通す (TKK を定義すると tkkref)
    src/kkgen.c     nasm / as63 の表を出す
