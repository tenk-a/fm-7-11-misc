# DriveWire

DriveWire という CoCo / NitrOS-9 方面の仕組みがあり、
ホストコンピュータとシリアル (RS-232C) クロスケーブルで接続し、
ホスト側の DriveWire サーバー経由でディスクイメージにアクセスする
というものです。

仕様自体は CoCo や NitrOS-9 に依存しないもので、
FM シリーズでも使えるようにしました。

他に、時間取得も行えるので、RTC のない古い PC でも
起動時に自動で時間を設定できます。

DriveWire 自体は、ファイルシステムを扱わず、
セクタ・データのやり取りをする仕組みで、ターゲット OS が扱える
ディスクフォーマットが対象になります。  
[公式仕様
サイト](https://github.com/DrPitre/DriveWire/wiki/DriveWire-Specification)

FM-11 の MS-DOS なら FAT12 512 バイト * 16bit セクタ (約 30MB)、
NitrOS-9 なら 256 バイト * 24bit セクタ
くらいまでのイメージを扱えます (はず)。

当然のことながら、フロッピーと比べても遅いです。  
おそいけれど 19200bps くらいなら使えなくもないかな、と。


## RS-232C クロスケーブル

RS-232C クロスケーブルは全線接続のものを使用。
(今どきは DB9 と書かれている模様)  
COM ポートがあるマシンならそれを素直にクロスケーブルで使うのが
安上がりでしょう。

USB 接続の場合、直接 USB ⇔ RS-232C 25pin オス の製品はなさそうで、

- USB-RS232C クロスケーブル (USB ⇔ DB9 メス) に、
  D-sub 9pin オス ⇔ 25pin オス変換コネクタ
- USB-RS232C ケーブル (USB ⇔ DB9 オス) に、
  D-sub 9pin オス ⇔ 25pin オス・クロスケーブル

のどちらかの組み合わせを用意することになります。  
すでに 9⇔25pin クロスケーブルを持っているなら後者が安上がりですが、
個人的にはケーブルがすっきりするので前者を使っています。

## drivewire-svr

CoCo 用の既存の DriveWire ホストツールでも動くのですが、
FM 用に実験等をすることもあり、公式アプリを参照して
AI で C++ で作ったものです。

```
drivewire-svr -s COM9 -b 19200 -0 md11_hdd.img
```

のような感じに立ち上げ、DriveWire 使用中は
立ち上げっぱなしにしておく必要があります。

| 指定 | 内容                                                       |
|------|------------------------------------------------------------|
| `-s` | シリアルポート (Windows は `COMn`、Linux は `/dev/ttyXXX`) |
| `-b` | 通信速度。FM 側の設定に合わせる (省くと 9600)              |
| `-0` | ドライブ 0 のディスクイメージ (`-1` `-2` `-3` も)          |

- 終わらせるのは Ctrl-C。
- シリアルポートは 1 つのプログラムしか開けないので、
  他の DriveWire サーバーや通信ソフトが同じポートを使っていると
  `cannot open ... in use by another program` で止まります。

詳しくは [tools/drivewire-svr/README.md](../tools/drivewire-svr/README.md)。


## FM-11 DIP スイッチ

FM-77AV 系では、プログラムで速度切り替え可能ですが、  
FM-11 は RS-232C の速度が DIP スイッチによる固定になります。

6809 も 8088 も 19200 BPS で動作するので、その設定をしています。

3 つの島があるうち真ん中の島が RS-232C の設定用で、

```
　　1 2 3 4 5 6 7 8
on  □■■■□□□■
off ■□□□■■■□
　　０１１１０００１
```

にしています。


## FM-11 MS-DOS / EDR-DOS

MS-DOS 4.0 と EDR-DOS で、使うドライバとコマンドは同じものです。

### FM-11 側

| 名前         | 書く場所     | すること                                 |
|--------------|--------------|------------------------------------------|
| `FMDW.SYS`   | CONFIG.SYS   | ホストのディスクイメージをドライブにする |
| `DWTIME.COM` | AUTOEXEC.BAT | ホストの日付と時刻を DOS に設定する      |

```
DEVICE=FMDW.SYS
```

- ドライブは E: になります。2D のインターフェースが無い機械と、
  CONFIG.SYS の `REM FM11=` の行に `FD2` を足したときは C: です。
- 扱えるのは FAT12 で 32MB までのイメージです。
- 起動のときにホストが答えなくても DOS は起動します。
  ホストが答えるまで、そのドライブが読めないだけです。
- ホストのイメージを別のものに替えるときは、DOS も起動し直します。
- `DWTIME` は、ホストが答えないときは何もせずに戻ります。
  `FMDW.SYS` を入れていなくても使えます。

### ディスクイメージ

| 名前                              | 中身                                                                                       |
|-----------------------------------|--------------------------------------------------------------------------------------------|
| `md11xtdv` `md11wddv` (`ed11...`) | ツール入り。`FMDW.SYS` と `DWTIME` が有効                                                  |
| `md11dwbt` (`ed11dwbt`)           | DriveWire のディスクを C: にする起動ディスク                                               |
| `md11_hdd.img` (`ed11_hdd.img`)   | 起動できるハードディスクのイメージ (30MB + 10MB、全部入り)。`drivewire-svr` にも流用できる |

`dwbt` のディスクで起動するときは、ホストで

```
drivewire-svr -s COMn -b 19200 -0 md11_hdd.img
```

を先に立ち上げておきます。

### ホスト側のイメージを作る

```
dskcnv new -X dos -g fat12 OUT.img [FILE ...]
dskcnv l OUT.img
dskcnv x -d DIR OUT.img
```

- `new -X dos -g fat12` は区画の無い FAT12 のイメージ (30MB) を作り、
  FILE を入れます。フォルダを 1 つだけ書くと、その中身がルートに入ります。
  `-g fat12:10m` のように大きさも書けます (320K〜32M)。
- `l` はイメージの中の一覧、`x` は取り出しです。

### ディスク・イメージの編集

単純な msdos の img ファイルなので、[junnno(N.Inoue)氏の
DiskExplorer](https://web.archive.org/web/20241218123715/https://hp.vector.co.jp/authors/VA013937/editdisk/) で
plain disk として開いて編集できます。

FM-11 とのファイルのやりとりを、img ファイルを通して行えます。


### 詳しい説明

- ドライバとコマンド: [86/fm11bios/README.md](../86/fm11bios/README.md)
- ホストのサーバー:
  [tools/drivewire-svr/README.md](../tools/drivewire-svr/README.md)
- イメージを作る、取り出す:
  [tools/dskcnv/README.md](../tools/dskcnv/README.md)
- MS-DOS 4.0 (setup の後にできる): `86\MS-DOS\v4.0-FM11` の `MANUAL.md`、
  `diskimage\README.md`
- EDR-DOS (setup の後にできる): `86\edrdos\fm11` の `README.md`、
  `diskimage\README.md`
