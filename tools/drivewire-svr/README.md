# drivewire-svr

DriveWire 4 のホスト (サーバ)。  
FM-7 / FM-11 系の NitrOS-9 や FM-11 の MS-DOS / EDR-DOS に、
ディスク、時刻、プリンタ、仮想シリアルを提供する。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 使い方

```
drivewire-svr -s DEVICE [-0 IMG] [-1 IMG] [-2 IMG] [-3 IMG] [options]
  -s, --serial-port DEV   シリアル: COMn、/dev/ttyXXX
  -b, --baud BAUD         シリアルの速さ (既定 9600)
  -0..-3, --disk0..--disk3 IMG
                          ドライブ 0-3 のイメージ
  -r, --read-only         これより後のイメージを読み出し専用で開く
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

速さは FM 側の設定に合わせる。19200 bps でうまく動かないときは、
両方を 9600 bps にしてみる。

Ctrl-C で終わる。書けないイメージは読み出し専用で開く。

## 仮想シリアル

NitrOS-9 の `/N1` などから、ホストを通して TCP/IP につなげる。

| コマンド                                   | 働き                                 |
|--------------------------------------------|--------------------------------------|
| `ATD host:port`                            | つなぐ (ポートを省くと 23)           |
| `tcp connect HOST PORT`                    | つなぐ                               |
| `tcp listen PORT`                          | 待ち受ける (127.0.0.1 だけ)          |
| `dw disk show`                             | ドライブの一覧                       |
| `dw disk insert N PATH`、`dw disk eject N` | ドライブ N にイメージを入れる / 外す |
| `dw net show`、`dw server status`          | 接続 / サーバの状態                  |

NitrOS-9 の `dw`、`telnet`、`inetd` も使える。

細かい動作は `doc/tec_memo.md`。

## ライセンス

zlib License (一部 Boost Software License 1.0)
