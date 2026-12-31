# mkdwdisk

FAT12 のディスクイメージを作る。  
FM-11 の MS-DOS / EDR-DOS で使う DriveWire 用のイメージのほか、
普通のフロッピーの形も作れる。

DriveWire 用のイメージを作る機能は [dskcnv](../dskcnv/README.md) (`-g fat12`)
に入った。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 使い方

```
mkdwdisk [-s SIZE | -f FMT] [-c CLUSTER] OUT.img [FILE ...]
         [--dir NAME FILE ...]
mkdwdisk -l IMG               ルートの一覧
mkdwdisk -x IMG NAME OUT      ルートのファイルを取り出す
```

FILE はルートに、`--dir NAME` の後のものはフォルダ NAME に入れる。
FILE がフォルダなら中身ごと入れる。名前は 8.3 の大文字になる。

| 指定         | 中身                                                      |
|--------------|-----------------------------------------------------------|
| なし         | 30MB。`FMDW.SYS` の既定の形                               |
| `-s SIZE`    | 大きさ。320K から 32M                                     |
| `-f FMT`     | フロッピーの形。`2d` `2dd` `2hd` `2hc` など dskimg と同じ |
| `-c CLUSTER` | クラスタの大きさ。512、1K から 32K                        |

30MB 以外のイメージを使うときは、FM-11 より先にホストを起動しておく。

```
mkdwdisk dw.img work\DOS work\CMDS
drivewire-svr -s COM3 -b 19200 -0 dw.img
```

速さは FM-11 の DIP スイッチに合わせる。19200 bps でうまく動かないときは、
両方を 9600 bps にしてみる。

## ライセンス

zlib License
