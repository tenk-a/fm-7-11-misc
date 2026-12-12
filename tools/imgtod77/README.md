# imgtod77

生の 2D / 2DD / 2HD イメージ (FM-11 の 2HD も) と D77 (D88) イメージを相互に
変換するツール。OS には依存しない。

ライセンス: zlib License

```
imgtod77 to-d77 IN.IMG OUT.D77 [--name NAME] [--interleave N]
                [--boot-interleave N]
imgtod77 to-img IN.D77 OUT.IMG      (to-2d も同じ)
imgtod77 info   IN.D77
imgtod77 unformatted OUT.D77 [--name NAME] [--media 2d|2dd|2hd]
```

生イメージの形は大きさで決める。

| 大きさ  | 形                                                                                                      |
|---------|---------------------------------------------------------------------------------------------------------|
| 327680  | 2D: 40 シリンダ x 2 面 x 16 x 256                                                                       |
| 655360  | 2DD: 80 シリンダ x 2 面 x 16 x 256                                                                      |
| 1025024 | 2HD: 77 シリンダ x 2 面 x 26 x 256                                                                      |
| 1021696 | FM-11 の 2HD: トラック 0 が 26 x 128 (FM)、ほかは 26 x 256 (F-BASIC や CP/M の既定の形。OS-9 / FLEX も) |
| 1178368 | FM-11 の 2HD: トラック 0 が 26 x 128 (FM)、ほかは 15 x 512 (DOS の 512 版)                              |
| 1256704 | FM-11 の 2HD: トラック 0 が 26 x 128 (FM)、ほかは 8 x 1024 (DOS の 1024 版)                             |

- D77 のトラック 0 の 128 バイトセクタは N=0、密度は単密度 (40h)。
  `86/fm11bios` の `mkfm11dos d77` と同じ出力 (`--name "FM-11 FDD"` のとき)。
- `--interleave N`: D77 の各トラックのセクタを、間隔 N の物理順に並べる
  (NitrOS-9 FM の rbfm7 の SS.WTrk と同じ順)。
  `--boot-interleave N` はシリンダ 0 (既定 1)。生イメージは論理順のまま。
- `to-img` は D77 のトラック 0 と 1 のセクタの数と長さから形を決め、
  トラック順に並べる。セクタは ID で探すので、interleave があっても
  論理順に戻る。
- ビルド: `make -C bld` で `bin/imgtod77` ができる (C コンパイラだけ)。
- 元は WSL の `09/flex/tools` の C++ 版 (`d77`)。
  OS に依存しないツールとして、C で作り直した
  (2D / 2DD / 2HD の出力はバイト単位で一致を確認)。

##

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。
