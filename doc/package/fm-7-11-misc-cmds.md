# fm-7-11-misc-cmds

FM-7 系 / FM-11 のディスクイメージを扱うツールを集めたもの。  
実機のディスクの読み書き、イメージからのファイルの取り出し、
DriveWire のホストなど。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 中身

### 実機の DOS で動くもの

| フォルダ | 動く所                        | 入っているもの                               |
|----------|-------------------------------|----------------------------------------------|
| `FM11\`  | FM-11 版 MS-DOS / EDR-DOS     | dskimg_r dskimg_w dskcpy dskfmt、format、sys |
| `PC98\`  | PC-9801 / 9821 と互換機の DOS | dskimg_r dskimg_w dskcpy dskfmt              |
| `PCAT\`  | PC/AT 互換機の DOS            | dskimg_r dskimg_w dskcpy dskfmt              |

| コマンド       | 働き                           |
|----------------|--------------------------------|
| `dskimg_r`     | ディスクを読んでイメージにする |
| `dskimg_w`     | イメージをディスクに書く       |
| `dskcpy`       | ディスクをディスクに写す       |
| `dskfmt`       | ディスクをフォーマットする     |
| `format` `sys` | FM-11 版 MS-DOS の FORMAT、SYS |

使い方は [dskimg.md](dskimg.md)。

### Windows で動くもの

| コマンド                                | 働き                                                                     | 説明                                 |
|-----------------------------------------|--------------------------------------------------------------------------|--------------------------------------|
| `dskcnv`                                | いろいろなシステムのイメージからの取り出し、作成、変換                   | [dskcnv.md](dskcnv.md)               |
| `drivewire-svr`                         | DriveWire のホスト。RS-232C でつないだ FM-7 / FM-11 などにディスクを貸す | [drivewire-svr.md](drivewire-svr.md) |
| `mkkkdic` `kkref` `tkkref` `kkgen`      | かな漢字変換 KKFEP と tkkfep の辞書を作る、試す                          | [kkdic.md](kkdic.md)                 |
| `dskimg_r` `dskimg_w` `dskcpy` `dskfmt` | 上の DOS 用と同じ操作を、Windows の FDD やイメージファイルに行う         | [dskimg.md](dskimg.md)               |

Windows 用の `dskimg_r` などで扱えるディスクは限られる
([dskimg.md](dskimg.md))。

## イメージを実機のディスクに書く

1. 使う機種のフォルダの `dskimg_w.exe` とイメージを、
   その機種の DOS で読めるディスクに写す。
2. 書き先のディスクをドライブに入れて、次のようにする (B: に書くとき)。

   ```
   dskimg_w IMAGE.d77 B:
   ```

FM-11 用のディスクを書ける機種:

| ディスク           | FM-11 | PC-98 | PC/AT |
|--------------------|:-----:|:-----:|:-----:|
| 2HD の起動ディスク |  ○   |  ○   |  △   |
| 2D                 |  ○   |  ×   |  ×   |

PC/AT は、BIOS が 1024 バイトのセクタを扱えるときだけ書ける。

## 実機のディスクからファイルを取り出す

1. 実機の DOS で、ディスクを読んでイメージにする (A: を読むとき)。

   ```
   dskimg_r -z A: DISK1
   ```

   `-z` を付けると zip になり、読めなかったセクタの情報も一緒に入る。
   イメージは、読むディスクとは別のドライブに書く。

2. できたファイルを Windows に写して、取り出す。zip のまま読める。

   ```
   dskcnv l DISK1.zip
   dskcnv x -d OUT DISK1.zip
   ```

   システム (MS-DOS、OS-9 / NitrOS-9、F-BASIC など) は中身から判定する。

読めなかったセクタにかかったファイルは、壊れているとして表示する。

## DriveWire のディスクを使う

Windows のイメージを、RS-232C でつないだ FM-11 の MS-DOS / EDR-DOS の
ドライブとして使う。

```
dskcnv new -X dos -g fat12 dw.img work\DOS work\CMDS
drivewire-svr -s COM3 -b 19200 -0 dw.img
```

速さは FM-11 の DIP スイッチに合わせる。19200 bps でうまく動かないときは、
両方を 9600 bps にしてみる。

1 行目で、2 つのフォルダを中身ごと入れた 30MB のイメージを作る。

## ライセンス

zlib License (`LICENSE`)。  
`drivewire-svr` は、[drivewire-svr.md](drivewire-svr.md) も参照。
