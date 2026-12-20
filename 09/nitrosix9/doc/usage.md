# nitrosix9 (仮) の使い方

## 入れ方

ドライブ 0 に入れて起動する。実機ではフロッピーディスクに書き込んで使う。

### MB-S1 (EmuB-S1)

エミュレータ EmuB-S1 用。実機用ではない。

OS-9 拡張カード (`$FE11`) と拡張 RAM が要る。拡張 RAM は 256KB 以上がよい。
本体の ROM ではなく、代替 ROM (`machine/mb-s1/altrom` でのみ確認。
MB-S1 の 7z では `altrom\`) で起動する。

1. `S1BAS2.ROM` を EmuB-S1 の ROM のフォルダに置く。
2. EmuB-S1 を次のように設定し、ディスクをドライブ 0 に入れて起動する。

| 設定            | 値    | `mbs1.ini` の `[control]`          |
|-----------------|-------|------------------------------------|
| システムモード  | S1    | `SystemMode = 0x7`                 |
| FDD タイプ      | 2HD   | `FddType = 3`                      |
| 拡張 RAM        | 256KB | `ExtendedRamSize = 3` (4 で 512KB) |
| OS-9 拡張カード | 使う  | `IoPort` のビット 8 を 1           |

## 使い始め

1. FM-11 と MB-S1 は時計が無いので、起動のとき日付と時刻を聞いてくる。  
   `2026/12/31 12:00:00` のように入れる。  
   DriveWire のホストがつながっていれば、そこから取るので聞かれない。
2. `login:` に `root` か `user` と入れる。  
   パスワードは付いていない。

※ MB-S1 は、起動したとき CAPS が入っている。

```
$ ls /bin
$ ls -l /etc | sort
$ cp /etc/rc /tmp/x; cmp /etc/rc /tmp/x; echo $?
$ for i in 1 2 3; do
> echo $i
> done
$ man ls
$ exit
```

## フォルダ

| 場所                 | 中身                                                  |
|----------------------|-------------------------------------------------------|
| `/bin`               | コマンド (NitrOS-9 のものも入る)                      |
| `/etc`               | `rc` (起動時に動く)、`profile` (ログイン時)、`passwd` |
| `/home`              | `root` のホーム。`user` は `/home/user`               |
| `/tmp` `/var` `/lib` | 空                                                    |
| `/hd`                | ハードディスクへ入れるためのもの (FM-11 だけ)         |
| `/usr/share/man`     | マニュアル                                            |
| `/sys`               | かな漢字の辞書、NitrOS-9 のコマンドが読むファイル     |

利用者は `/etc/passwd` に 1 行 1 人で書く。

```
名前:パスワード:利用者番号:グループ番号:注釈:ホーム:シェル
```

パスワードは平文。空なら聞かれず、`*` ならログインできない。

## コマンド

`sh` と UNIX のコマンド (unixtools) と、NitrOS-9 のコマンドが入っている。

```
basename cat chmod chown clear cmp cp cut date df diff dirname du echo env
false find grep head hexdump id kill ln login ls man mkdir more mv od printf
ps pwd rm rmdir sed sh sleep sort stty tail tee test touch tr true uname
uniq wc which whoami xargs
```

使い方は `man 名前`、エラーの番号の意味は `man errors`。

- `/etc` のファイルと `sh` のスクリプトの行末は LF、`/sys` のファイルは CR。
- メモリが足りないと `error 207` になる。長いパイプや `sh` の重なりを減らす。
- MB-S1 では、`iniz r0` で空きメモリから RAM ディスク `/R0` を作れる。

### NitrOS-9 のコマンド

| 用途               | コマンド                                                                           |
|--------------------|------------------------------------------------------------------------------------|
| ディスク           | `format` `backup` `dcheck` `verify` `ded` `dmode` `megaread` `hdboot` (FM-11 だけ) |
| 装置               | `devs` `iniz` `deiniz` `irqs` `xmode` `park` `fminfo`                              |
| モジュールとメモリ | `mdir` `ident` `load` `link` `unlink` `save` `mfree` `mmap` `pmap` `smap` `dmem`   |
| 開発               | `asm` `disasm` `debug` `binex` `exbin` `padrom`                                    |
| 通信               | `dwtime` `dwset` `dw` `telnet` `inetd` `tsmon`                                     |
| そのほか           | `edit` `build` `shell` (Shell+) `bawk` `pick` `error` `printerr` `keyrpt`          |

次のものは、代わりに UNIX のコマンドを使う。

| NitrOS-9           | 代わり          | NitrOS-9       | 代わり    |
|--------------------|-----------------|----------------|-----------|
| `attr`             | `ls -l` `chmod` | `help`         | `man`     |
| `copy` `dsave`     | `cp`            | `free`         | `df`      |
| `del` `deldir`     | `rm` `rmdir`    | `list` `merge` | `cat`     |
| `dir` `dirsort`    | `ls`            | `makdir`       | `mkdir`   |
| `display` `prompt` | `printf`        | `procs`        | `ps`      |
| `dump`             | `hexdump` `od`  | `rename`       | `mv`      |
| `pxd`              | `pwd`           | `setime` (AV)  | `date -s` |
| `tmode`            | `stty`          |                |           |

NitrOS-9 のコマンドには、パス名を `/dd/etc/rc` や `/d1` のように渡す。

## かな漢字変換

FM-11 と FM77AV では、かな漢字変換 `tkkfep` が起動のとき入る。
要らなければ `/etc/rc` の `tkkfep` の行を消す。
大きい `kkfep` を使うときは、`/etc/rc` の `tkkfep` の行を
`kkfep /dd/sys/kkdic.dic < /Term &` に替える (すぐ下のコメントの行)。

| キー      | 動き                                          |
|-----------|-----------------------------------------------|
| PF10      | 入 / 切                                       |
| 英字      | ローマ字でかなを入れる (英大文字は全角の英字) |
| SPACE、↓ | 変換、次の候補                                |
| ↑        | 前の候補                                      |
| ← →     | 文節を縮める / 伸ばす                         |
| PF6 PF7   | ひらがな / カタカナ                           |
| RETURN    | その文節を確定 (残りは続けて変換できる)       |
| BS、ESC   | 読みに戻る                                    |

## ハードディスク (FM-11)

エミュレータでのみ確認。 

約 10MB (M2233B) のハードディスクを `/W0` `/W1` として使える。

初期化する。中身は全部消える。

```
$ format /w0 l
```

確認には `y`、`Disk name:` に名前、`Physical Verify` には `n` と答える。

ハードディスクから起動できるようにするには、続けて root で次を動かす。
このディスクの中身を全部写すので、数分かかる。

```
$ /dd/HD/install
```

終わったら、DIP スイッチの起動の設定をハードディスクにして起動する。

## DriveWire

RS-232C でつないだホストで [drivewire-svr][dw] などのサーバーを動かすと、
ホストのディスクイメージを `/X0` `/X1` として使える。

```
drivewire-svr -s COM9 -b 19200 -0 disk.dsk
```

| 機種     | RS-232C                  | 通信速度                                             |
|----------|--------------------------|------------------------------------------------------|
| FM-11    | ch 0                     | 本体の DIP スイッチの値 (19200 bps で使える)         |
| FM77AV系 | 本体の RS-232C (`$FD06`) | 9600 bps。`dwset 19200` で 19200 bps (AV40 で使える) |
| MB-S1    | 本体の RS-232C           | 本体の DIP スイッチの値 (9600 bps で使える)          |

```
$ ls /X0
$ cp memo.txt /X0/memo.txt
$ dcheck /x0
```

日付と時刻は、起動のときホストに合わせる。
`inetd > /dev/null &` を動かしておくと、ホストの TCP ポート 6809 に
telnet でつないでログインできる。

[dw]: https://github.com/tenk-a/fm-7-11-misc

