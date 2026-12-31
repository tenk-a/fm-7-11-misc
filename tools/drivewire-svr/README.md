# drivewire-svr

DriveWire 4 のホスト (サーバ)。  
シリアルでつないだレトロ PC に、外部ドライブ、時刻、プリンタの機能を
提供する。

FM-11 / FM-7 系の NitrOS-9 や、FM-11 の MS-DOS / EDR-DOS で使うために
作ったものだが、機種を限らず、DriveWire に対応した環境で使える
汎用のツールを目指している。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 使い方

```
drivewire-svr -s DEVICE [-0 IMG] [-1 IMG] [-2 IMG] [-3 IMG] [options]
  -s, --serial-port DEV   シリアル: COMn、/dev/ttyXXX
  -b, --baud BAUD         シリアルの速さ (既定 9600)
  -0..-3, --disk0..--disk3 IMG
                          ドライブ 0-3 のイメージ
  -r, --read-only         これより後のイメージを読み出し専用で開く
  -n, --partition N       これより後のハードディスクのイメージで、
                          N 番目の FAT の区画を使う (既定 1)
  -R, --raw               これより後のイメージを、形式を調べずに
                          先頭からそのまま使う
  -t, --timeout MS        要求の途中で次のバイトを待つ時間 (既定 500)
  -v, --verbose           要求を表示する (-vv、-vvv でさらに詳しく)
  -L, --log               drivewire.log にも書く
  -l, --log-file FILE     FILE にも書く
  -P, --printer FILE      プリンタの出力 (既定 drivewire.prt)
  -h, --help
```

```
drivewire-svr -s COM5 -b 19200 -0 dw.img          Windows
drivewire-svr -s /dev/ttyUSB0 -b 19200 -0 dw.img  Linux
```

速さは、つなぐ相手の設定に合わせる。19200 bps でうまく動かないときは、
両方を 9600 bps にしてみる。

Ctrl-C で終わる。書けないイメージは読み出し専用で開く。

## ディスクイメージ

データをそのまま並べたイメージ (`.img`、`.dsk` など) を使う。
`.d77` は使えない。

ハードディスクのイメージは、先頭にある区画表や起動用の領域を飛ばして、
中のボリュームだけをドライブとして見せる。
飛ばしたときは、起動時の表示に `(hard disk image)` と出る。

| 認識する形式                                | ドライブになる所                       |
|---------------------------------------------|----------------------------------------|
| PC/AT (MBR 形式)、FM-11 の MS-DOS / EDR-DOS | 最初の FAT の区画                      |
| PC-98 (`.nhd`、`.hdi`、`.hdn` など)         | 最初の FAT の区画                      |
| FM-11 の NitrOS-9                           | 起動用の領域 (先頭の 8KB) の後ろすべて |

- FAT は FAT12 / FAT16 / FAT32。2 番目以降の区画は `-n` で選ぶ。
- PC/AT の形式は、セクタ長 512 バイトのもの。区画の番号は、基本区画、
  拡張区画の中の論理ドライブの順に数える。
- 1 つのイメージの 2 つの区画を、別々のドライブにしてもよい
  (`-0 hd.img -n 2 -1 hd.img`)。
- 1 つのドライブで読み書きできるのは、先頭の 4GB まで。
- ほかの形式と、区画表の無いイメージは、先頭からそのまま使う。
- `-R` を付けると、ハードディスクのイメージも先頭からそのまま使う。
- エミュレータの HDD と同時には使わない。

## 仮想シリアル (実験)

CoCo の NitrOS-9 にある仮想シリアルを、FM-11 / FM-7 系の NitrOS-9 に
移植したが、まだ実験段階。

命令は `doc/tec_memo.md`。

## ライセンス

zlib License (一部 Boost Software License 1.0)
