# NitrOS-9 for MB-S1 / BML3

日立 MB-S1 用の NitrOS-9 Level 1 と nitrosix9 (仮)、
BML3 (ベーシックマスター レベル3) 用の NitrOS-9 Level 1 のディスクイメージ。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。  
エミュレータ EmuB-S1 用。実機用ではない。

## ディスク

### MB-S1

| ファイル          | 媒体 | 内容                                                                                                                                                        |
|-------------------|------|-------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `nis1l1mx.d77`    | 2HD  | ツール入り                                                                                                                                                  |
| `nis1l1bt.d77`    | 2HD  | 基本                                                                                                                                                        |
| `nxs1mix.d77`     | 2HD  | nitrosix9 (仮)。コマンドやフォルダ構成を UNIX 風にしてみたお試し。OS-9 拡張カード用。[nitrosix9.md](nitrosix9.md)、使い方は [doc/usage.md](doc/usage.md) へ |
| `nis1l1mx_dw.img` |      | DriveWire のホスト側のイメージ (`nis1l1mx.d77` 用)                                                                                                          |

まずは `nis1l1mx.d77`。

### BML3

| ファイル       | 媒体 | 内容 |
|----------------|------|------|
| `nil3l1bt.d77` | 2D   | 基本 |

RAM 64KB と 5 インチ 2D のドライブを使う (Mark 5 相当)。
MB-S1 の L3 モードでも動く。

## 入れ方 (EmuB-S1)

EmuB-S1 で、本体の ROM の代わりに `altrom\` の代替 ROM
([altrom/README.md](altrom/README.md)) で起動する。

1. 代替 ROM を、EmuB-S1 の ROM のフォルダに置く。
   同じ名前の ROM があるなら、別のフォルダに分ける。
2. EmuB-S1 を次のように設定し、ディスクをドライブ 0 に入れて起動する。

   | 機種  | 代替 ROM     | システムモード | FDD のタイプ (`FddType`) |
   |-------|--------------|----------------|--------------------------|
   | MB-S1 | `S1BAS2.ROM` | S1             | 3 (2HD)                  |
   | BML3  | `L3BAS.ROM`  | L3             | 2 (5 インチ 2D)          |

3. 日付と時刻を聞かれたら `2026/12/17 12:00:00` のように入れる。

起動したときは CAPS が入っている。`sh` や UNIX のコマンドを使うときは、
CAPS キーで小文字にする。

`/DD` が起動したディスク、`/D0`〜`/D3` がドライブ 0〜3。

## 足したプログラム

`mx` のディスクと `nis1l1mx_dw.img` に入っている。

- `/dd/bin`: UNIX 風シェル `sh` と UNIX のコマンド
  ([unixtools.md](unixtools.md))。
  `/dd/bin/sh` で始め、`exit` で戻る。

## DriveWire

RS-232C でつないだパソコンのディスクイメージを、ドライブとして使う。
パソコンでは `fm-7-11-misc-cmds.7z` の `drivewire-svr` などを動かす。

```
drivewire-svr -s COM3 -b 19200 -0 nis1l1mx_dw.img
```

`nis1l1mx.d77` で起動すると、`/X0` `/X1` として使える。
`nis1l1mx_dw.img` (120MB) にはコマンド全部が入っている。

つなぐのは本体の RS-232C。通信の速さは DIP スイッチに合わせる。
19200bps でうまく動かないときは、両方を 9600bps にしてみる。

## ライセンス

- NitrOS-9: [The NitrOS-9 Project](https://github.com/nitros9project/nitros9)
  のもの。
- unixtools: zlib License (`LICENSE`)
- 代替 ROM: zlib License (`altrom\LICENSE`)
