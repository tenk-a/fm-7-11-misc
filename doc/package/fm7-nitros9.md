# NitrOS-9 for FM-7 / FM77AV

FM-7 / FM-77 / FM77AV 用の NitrOS-9 と nitrosix9 (仮) のディスクイメージ。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。  
動作確認はエミュレータだけ。

## ディスク

| ファイル          | 機種                  | 媒体 | 内容                                                                                                                                     |
|-------------------|-----------------------|------|------------------------------------------------------------------------------------------------------------------------------------------|
| `ni20l2mx.d77`    | FM77AV20 以降         | 2DD  | Level 2。ツール入り、漢字の表示と入力                                                                                                    |
| `ni40l2mx.d77`    | FM77AV40 / AV40EX     | 2DD  | `ni20l2mx` の 640x400 版                                                                                                                 |
| `ni4el2mx.d77`    | FM77AV40EX / AV40SX   | 2DD  | `ni40l2mx` の画面を拡張サブモニタで出す版                                                                                                |
| `ni20l2bt.d77`    | FM77AV20 以降         | 2DD  | Level 2                                                                                                                                  |
| `ni7al2bt.d77`    | FM77AV                | 2D   | Level 2                                                                                                                                  |
| `ni77l1bt.d77`    | FM-7 / FM-77 / FM77AV | 2D   | Level 1                                                                                                                                  |
| `ni77l1bk.d77`    | FM-7 / FM-77 / FM77AV | 2D   | `ni77l1bt` の漢字版                                                                                                                      |
| `nx20mix.d77`     | FM77AV20 以降         | 2DD  | nitrosix9 (仮)。コマンドやフォルダ構成を UNIX 風にしてみたお試し。[nitrosix9.md](nitrosix9.md)、使い方は [doc/usage.md](doc/usage.md) へ |
| `ni20l2mx_dw.img` |                       |      | DriveWire のホスト側のイメージ (`mx` のディスク用)                                                                                       |

まずは `ni20l2mx.d77`。FM77AV なら `ni7al2bt.d77`、FM-7 なら `ni77l1bt.d77`。

漢字版には漢字 ROM が要る。使えるメモリは約 1.1KB 減る。  
FM-8 では動かない。

## 入れ方

エミュレーターには d77 をそのまま入れる。  
実機では、`fm-7-11-misc-cmds.7z` の `dskimg_w` でディスクに書く。
2DD は PC-98、2D は FM-11 で書ける。

ドライブ 0 に入れて起動する。日付と時刻を聞かれたら
`2026/12/17 12:00:00` のように入れる。

`/DD` が起動したディスク、`/D0` `/D1` が 2D、`/E0` `/E1` が 2DD のドライブ。

## 足したプログラム

`mx` のディスクと `ni20l2mx_dw.img` に入っている。
`tkkfep` `kkfep` は、この NitrOS-9 用。

- `/dd/bin`: UNIX 風シェル `sh` と UNIX のコマンド
  ([unixtools.md](unixtools.md))。
  `/dd/bin/sh` で始め、`exit` で戻る。
- `tkkfep`: かな漢字変換。漢字を表示できる機種だけ
- `kkfep`: 大きい版のかな漢字変換。Level 2 の `mx` のディスクにある

### tkkfep

PF10 で入 / 切。ローマ字かカナキーで読みを打ち、SPACE で変換する。

| キー        | 働き                      |
|-------------|---------------------------|
| SPACE ↓ ↑ | 次 / 前の候補             |
| ← →       | 文節の長さ                |
| ENTER       | 先頭の文節を確定          |
| BS ESC      | 読みに戻る                |
| PF6 PF7     | ひらがな / カタカナにする |

Level 2 では起動のときに始まる。Level 1 の漢字版では、次のように打って始める。

```
tkkfep /dd/sys/tkkdic.dic </term &
```

`kkfep` を使うときは、`/dd/startup` の `tkkfep` の行を
`kkfep /dd/sys/kkdic.dic </term &` に替える。

## DriveWire

RS-232C でつないだパソコンのディスクイメージを、ドライブとして使う。
パソコンでは `fm-7-11-misc-cmds.7z` の `drivewire-svr` などを動かす。

```
drivewire-svr -s COM3 -b 19200 -0 ni20l2mx_dw.img
```

`mx` のディスクで起動すると、`/X0` `/X1` として使える。
`ni20l2mx_dw.img` (120MB) にはコマンド全部と大きい辞書が入っている。

FM77AV は 9600bps で始まるので、`dwset 19200` で 19200bps にする (FM77AV40 で
動作)。19200bps でうまく動かないときは、`dwset` をせず、サーバーを
`-b 9600` で動かす。

## ライセンス

- NitrOS-9: [The NitrOS-9 Project](https://github.com/nitros9project/nitros9)
  のもの。
- unixtools、`tkkfep`、`kkfep`: zlib License (`LICENSE`)。
  辞書は元の pubdic+ の許諾に従う。
