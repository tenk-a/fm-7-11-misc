# fm-7-11-misc-cmds

FM-7 系 / FM-11 のディスクイメージを扱うツールを集めたもの。  
実機のディスクの読み書き、イメージからのファイルの取り出し、
DriveWire のホストなど。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

## 中身

### 実機の DOS で動くもの

機種ごとのフォルダに分けてある。同じ名前でも中身は違うので、
使う機種のフォルダのものを使う。

| フォルダ | 動く所                        | 入っているもの                               |
|----------|-------------------------------|----------------------------------------------|
| `FM11\`  | FM-11 版 MS-DOS / EDR-DOS     | dskimg_r dskimg_w dskcpy dskfmt、format、sys |
| `PC98\`  | PC-9801 / 9821 と互換機の DOS | dskimg_r dskimg_w dskcpy dskfmt              |
| `PCAT\`  | PC/AT 互換機の DOS            | dskimg_r dskimg_w dskcpy dskfmt              |

| コマンド   | 働き                           | 説明        |
|------------|--------------------------------|-------------|
| `dskimg_r` | ディスクを読んでイメージにする | `dskimg.md` |
| `dskimg_w` | イメージをディスクに書く       | 同上        |
| `dskcpy`   | ディスクをディスクに写す       | 同上        |
| `dskfmt`   | ディスクをフォーマットする     | 同上        |
| `format`   | FM-11 版 MS-DOS の FORMAT      | 同上        |
| `sys`      | FM-11 版 MS-DOS の SYS         | 同上        |

### Windows で動くもの

コマンドプロンプトなどから使う。

| コマンド                                | 働き                                                                 | 説明               |
|-----------------------------------------|----------------------------------------------------------------------|--------------------|
| `msdosImg2file`                         | MS-DOS、Human68k のイメージからファイルを取り出す                    | `msdosImg2file.md` |
| `os9img2file`                           | OS-9 / NitrOS-9 のイメージからファイルを取り出す                     | `os9img2file.md`   |
| `mkdwdisk`                              | FAT12 のイメージを作ってファイルを入れる                             | `mkdwdisk.md`      |
| `imgtod77`                              | 生イメージと D77 (D88) を相互に変換する                              | `imgtod77.md`      |
| `drivewire-svr`                         | DriveWire のホスト。RS-232C でつないだ FM-7 / FM-11 にディスクを貸す | `drivewire-svr.md` |
| `mkkkdic` `kkref` `tkkref` `kkgen`      | かな漢字変換 KKFEP の辞書を作る、試す                                | `kkdic.md`         |
| `dskimg_r` `dskimg_w` `dskcpy` `dskfmt` | 上の DOS 用と同じ操作を、ディスクの代わりにイメージファイルに行う    | `dskimg.md`        |

Windows 用の `dskimg_r` などは、実物のディスクを読み書きできない。
実物のディスクには `FM11\` `PC98\` `PCAT\` のものを DOS で使う。

## イメージを実機のディスクに書く

1. 使う機種のフォルダの `dskimg_w.exe` とイメージを、
   その機種の DOS で読めるディスクに写す。
2. 書き先のディスクをドライブに入れて、次のようにする (B: に書くとき)。

   ```
   dskimg_w IMAGE.d77 B:
   ```

書き先の中身は消える。形式が違えばフォーマットしてから書く。

FM-11 用のディスクを書ける機種は、次のとおり。

| ディスク           | FM-11 | PC-98 | PC/AT |
|--------------------|:-----:|:-----:|:-----:|
| 2HD の起動ディスク |  ○   |  ○   |  ×   |
| 2D                 |  ○   |  ×   |  ×   |

- 2HD の起動ディスクは先頭トラックが単密度で、PC/AT の BIOS では書けない。
- FM-11 で書くには、FM-11 版の MS-DOS か EDR-DOS が起動していること。

## 実機のディスクからファイルを取り出す

1. 実機の DOS で、ディスクを読んでイメージにする (A: を読むとき)。

   ```
   dskimg_r -z A: DISK1
   ```

   `-z` を付けると zip になり、読めなかったセクタの情報も一緒に入る。
   イメージは、読むディスクとは別のドライブに書く。

2. できたファイルを Windows に写して、取り出す。zip のまま読める。

   ```
   msdosImg2file tree DISK1.zip
   msdosImg2file get -dOUT DISK1.zip
   ```

   OS-9 / NitrOS-9 のディスクなら `os9img2file` を同じように使う。

読めなかったセクタにかかったファイルは、壊れているとして表示する。

## DriveWire のディスクを使う

Windows のイメージを、RS-232C でつないだ FM-11 の MS-DOS / EDR-DOS の
ドライブとして使う。

```
mkdwdisk dw.img work\DOS work\CMDS
drivewire-svr -s COM3 -b 9600 -0 dw.img
```

1 行目は `work\DOS` と `work\CMDS` のフォルダを中身ごと入れた 30MB の
イメージを作る。`COM3` はつないだポートに合わせる。

## ライセンス

ツールごとのライセンス名は各説明に、ライセンス文は [LICENSE](LICENSE) にある。
