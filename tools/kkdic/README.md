# kkdic

kkfep (軽い かな漢字変換 FEP) の辞書を作るツールと、
変換の C 版 (参照エンジン)。  
設計は [doc/kkfep.md](../../doc/kkfep.md)、
MS-DOS 版は [86/kkfep](../../86/kkfep)。

ライセンス: zlib License (作った辞書は pubdic+ の許諾に従う)

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## ツール

| 名前      | 役目                                                                                                                                   |
|-----------|----------------------------------------------------------------------------------------------------------------------------------------|
| `mkkkdic` | pubdic+ (`*.p`、EUC-JP) → `KKDIC.DIC`。`-t` で tkk の辞書 (TKK1)                                                                      |
| `kkref`   | 変換の C 版。キー列を通して確定した Shift_JIS を出す。asm 版の正                                                                       |
| `tkkref`  | tkk (品詞・活用なしの最長一致、直近に選んだ候補を先に出す学習) の C 版。辞書は TKK1。使い方は kkref と同じ。`09/kkfep` の tkk.asm の正 |
| `kkgen`   | ローマ字・付属語・活用・カナキーの表を nasm の表 (`kktab.inc`) に出す。`-6809` で as63 の表 (位置独立)、`-tkk` で tkk の表             |

```
mkkkdic [-t] [-2] [-f MINFQ] [-m MAXBYTES] -o OUT.DIC FILE.p|FILE.t...
kkref [-v] [-k] [-b KEYS] DIC [SCRIPT...]
```

- 入力は pubdic+ の形 (`読み 字 #品詞 頻度`)。
  名前が `.t` で終わるファイルは Canna のテキスト辞書の形
  (`読み #品詞[*頻度] 字 字 ... [#品詞 字 ...]`) として読む。
- `mkkkdic -2` は第 2 水準も入れる (既定は第 1 水準 + 非漢字)。
  `-m` は大きさの上限 (優先度の低い順、
  同じ優先度では読みと文字の長い語から落とし、収まるところを二分探索で決める)。
- キー列は文字そのままと
  `{SP} {CR} {BS} {ESC} {L} {R} {U} {D} {TAB} {F6}-{F10}`、
  `{hh}` (1 バイト、カナキーなど)。
  SCRIPT を省くと標準入力から 1 行 1 本。`-v` はキーごとに未確定を出す、
  `-k` は学習を次の行に持ち越す、`-b` は KKTEST.COM 用に 16 ビットのキー列
  (FFFFh で 1 本の終わり) を書く。

## ビルド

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
- tkk の辞書 (`-t`、TKK1): 256 バイトのブロック、
  品詞と頻度を持たない (同じ字の候補は 1 つ)。
  1 つの読みは 1 ブロックに収まるまで。
  同じ大きさの KKD1 とほぼ同じ数の語が入る。
  `TKKDIC.TXT` は KKDIC.TXT と同じ文。

  | 辞書        | バイト  | 読み   | 候補   |
  |-------------|---------|--------|--------|
  | TKKDMAX.DIC | 312,064 | 27,098 | 39,469 |
  | TKKDIC.DIC  | 299,776 | 26,351 | 37,644 |
  | TKKD128.DIC | 131,072 | 12,369 | 17,223 |
  | TKKD64.DIC  | 65,536  | 6,433  | 8,481  |
  | TKKD32.DIC  | 32,768  | 3,317  | 4,167  |
  `-2` で作ると 312,320 バイト (Fm11.exe では第 2 水準を出せない)。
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
