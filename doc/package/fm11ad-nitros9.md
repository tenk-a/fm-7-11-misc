# NitrOS-9 for FM-11

FM-11 用の NitrOS-9 (Level 1、Level 2) と nitrosix9 (仮) のディスクイメージ。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。  
動作確認はエミュレータ (Fm11.exe) だけ。

## ディスク

| ファイル         | 媒体 | 内容                                                                                                                                     |
|------------------|------|------------------------------------------------------------------------------------------------------------------------------------------|
| `ni11l2mx.d77`   | 2HD  | ツール入り。漢字の表示と入力                                                                                                             |
| `ni11l2bt.d77`   | 2HD  | 基本                                                                                                                                     |
| `ni10l2bt.d77`   | 2D   | 基本                                                                                                                                     |
| `ni11l1bt.d77`   | 2HD  | Level 1 の基本                                                                                                                           |
| `ni10l1bt.d77`   | 2D   | Level 1 の基本                                                                                                                           |
| `nx11mix.d77`    | 2HD  | nitrosix9 (仮)。コマンドやフォルダ構成を UNIX 風にしてみたお試し。[nitrosix9.md](nitrosix9.md)、使い方は [doc/usage.md](doc/usage.md) へ |
| `ni11l2_hdd.img` | HDD  | 起動できるハードディスク (M2233B)。中身は `mx` と同じ。`drivewire-svr` にも流用できる                                                    |

まずは `ni11l2mx.d77`。2HD のドライブがなければ `ni10l2bt.d77`。

### 6309 用

CPU を HD6309 に替えた FM-11 用の Level 2。6809 では起動しない。

| ファイル       | 媒体 | 内容                  |
|----------------|------|-----------------------|
| `ni11n2mx.d77` | 2HD  | `ni11l2mx.d77` と同じ |
| `ni11n2bt.d77` | 2HD  | 基本                  |
| `ni10n2bt.d77` | 2D   | 基本                  |

## 入れ方

エミュレーターには d77 をそのまま入れる。  
実機では、`fm-7-11-misc-cmds.7z` の `dskimg_w` でディスクに書く。
2HD は PC-98 か FM-11、2D は FM-11 で書ける。

```
dskimg_w ni11l2mx.d77 B:
```

DIP スイッチを 6809 のモードにし、ドライブ 0 に入れて起動する。
使えるようになるまで 40 秒ほどかかる。
日付と時刻を聞かれたら `2026/12/17 12:00:00` のように入れる。

`/DD` が起動したディスク、`/D0` `/D1` が 2D、`/H0` `/H1` が 2HD のドライブ。

## 足したプログラム

`mx` のディスクと `ni11l2_hdd.img` に入っている。
`tkkfep` `kkfep` は、この NitrOS-9 用。

- `/dd/bin`: UNIX 風シェル `sh` と UNIX のコマンド
  ([unixtools.md](unixtools.md))。
  `/dd/bin/sh` で始め、`exit` で戻る。
- `tkkfep`: かな漢字変換。起動のときに始まる。
- `kkfep`: 大きい版のかな漢字変換

### tkkfep

PF10 で入 / 切。ローマ字かカナキーで読みを打ち、SPACE で変換する。

| キー        | 働き                      |
|-------------|---------------------------|
| SPACE ↓ ↑ | 次 / 前の候補             |
| ← →       | 文節の長さ                |
| ENTER       | 先頭の文節を確定          |
| BS ESC      | 読みに戻る                |
| PF6 PF7     | ひらがな / カタカナにする |

エミュレータで PF10 が効かないときは、`/dd/startup` の `tkkfep` の後に
`-o` を足すと、入の状態で始まる。

`kkfep` を使うときは、`/dd/startup` の `tkkfep` の行を
`kkfep /dd/sys/kkdic.dic </term &` に替える。

## ハードディスク

M2230B (約 5MB) から M2243B (約 67MB) までのハードディスクを 4 台まで、
`/W0`〜`/W3` として使える。
nitrosix9 (仮) での使い方は [doc/usage.md](doc/usage.md)。

`ni11l2_hdd.img` は、起動できるハードディスクのイメージ。
コマンド全部と大きい辞書が入っている。
Fm11.exe では HDD0 に指定し、DIP スイッチの起動の設定をハードディスクにする。
HDD1〜HDD3 に指定したときは、DIP スイッチのドライブも 1〜3 にする。
`/DD` は起動したハードディスクになる。

空のハードディスクは、初期化してから使う。**中身は全部消える。**

```
format /w0 l
```

確認には `y` を 2 回押し、`Disk name:` に名前を入れ、
`Physical Verify desired?` には `n` を押す。

`/W0` から起動できるようにするには、続けて次を動かす。
`/DD` の中身を全部写すので、10 分ほどかかる。

```
/dd/HD/install
```

終わったら、DIP スイッチの起動の設定をハードディスクにして起動する。

Fm11.exe で空のハードディスクから始めるときは、空のファイルを作って
HDD0 に指定する。

```
fsutil file createnew fm11hd.img 10321920
```

## DriveWire

RS-232C でつないだパソコンのディスクイメージを、ドライブとして使う。
パソコンでは `fm-7-11-misc-cmds.7z` の `drivewire-svr` などを動かす。
`drivewire-svr` には、ハードディスクのイメージ `ni11l2_hdd.img` をそのまま
流用できる。

```
drivewire-svr -s COM3 -b 19200 -0 ni11l2_hdd.img
```

`mx` のディスクで起動すると、`/X0` `/X1` として使える。
ハードディスクとして使っている間は、`drivewire-svr` に指定しない。

つなぐのはチャネル 0。通信の速さは DIP スイッチに合わせる。

## ライセンス

- NitrOS-9: [The NitrOS-9 Project](https://github.com/nitros9project/nitros9)
  のもの。
- unixtools、`tkkfep`、`kkfep`: zlib License (`LICENSE`)。
  辞書は元の pubdic+ の許諾に従う。
