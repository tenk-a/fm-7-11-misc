# ディスクイメージの作り方と名前

## 形式

- d77。
- NitrOS-9 と nitrosix9 (仮) のセクタ長は 256 バイト。
- MS-DOS 系 (FAT) のフォーマットのセクタ長は、FM-11 の 2HD は 1024 バイト、
  それ以外は 512 バイト。
- 名前は 8.3 (MS-DOS 上で書き込むことがあるため)。
  ホスト側のファイル名は小文字。

## 名前 = OS (2) + 機種 (2) + 内容 (4 まで) + `.d77`

例: `ni11l2mx.d77`、`md11xtdv.d77`。

| OS   |                                                                  |
|------|------------------------------------------------------------------|
| `ni` | NitrOS-9                                                         |
| `nx` | nitrosix9 (仮)。コマンドやフォルダ構成を UNIX 風にしてみたお試し |
| `md` | MS-DOS 4.0                                                       |
| `ed` | EDR-DOS (内部 OS バージョン 7)                                   |

| 機種 |                                                 | 媒体 |
|------|-------------------------------------------------|------|
| `77` | FM-7 / FM-77 / FM77AV                           | 2D   |
| `7a` | FM77AV                                          | 2D   |
| `20` | FM77AV20 以降                                   | 2DD  |
| `40` | FM77AV40 / AV40EX の 640x400                    | 2DD  |
| `4e` | FM77AV40EX / AV40SX の 640x400 (拡張サブモニタ) | 2DD  |
| `10` | FM-11                                           | 2D   |
| `11` | FM-11                                           | 2HD  |
| `l3` | BML3                                            | 2D   |
| `s1` | MB-S1                                           | 2HD  |

## 内容

| 内容   | 中身                                                         |
|--------|--------------------------------------------------------------|
| `base` | 公式配布のディスクに準じた移植。機種のモード調整ツールを足す |
| `mix`  | NitrOS-9。非公式ツールを足したもの (下の「NitrOS-9 の内容」) |
| `wddv` | MS-DOS / EDR-DOS。wide の DOS/V で起動                       |
| `xtdv` | MS-DOS / EDR-DOS。xt の DOS/V で起動                         |
| `dwbt` | ホストの DriveWire のディスクを使うための起動ディスク        |

- DriveWire のホスト側イメージ: OS-9 系は 120MB、
  FAT 系 (MS-DOS / EDR-DOS) は 30MB。ホスト側はプログラム全部入りとする。
  大きめの FEP 辞書も置く。

### NitrOS-9 の内容

レベル (2) + 種類 (2)。例: `nis1l1bt.d77`、`ni11l2mx.d77`。

| レベル |                                                                      |
|--------|----------------------------------------------------------------------|
| `l1`   | Level 1                                                              |
| `l2`   | Level 2                                                              |
| `n2`   | Level 2 の 6309 ネイティブモード版 (CPU を HD6309 に替えた FM-11 用) |

| 種類 | 中身                                                                    |
|------|-------------------------------------------------------------------------|
| `bt` | 基本。上の表の `base`                                                   |
| `mx` | `bt` に、DriveWire、`tkkfep` (辞書)、UNIX 風のコマンドを足したもの      |
| `bk` | FM-7 の Level 1 だけ。`bt` の漢字あり。`tkkfep` と 128KB の辞書も入れる |
| `hd` | FM-11 のハードディスク (M2233B) の生イメージ `.img`。中身は `mx` と同じ |

- `mx` は 1 枚に収まる機種だけ: `ni20l2mx`、`ni40l2mx`、`ni4el2mx`、
  `ni11l2mx`、`ni11n2mx`、`nis1l1mx`。
  2D の機種 (`77` `7a` `10` `l3`) には作らない。
- DriveWire のホスト側イメージは機種ごとに 1 つで、`mx` と同じ名前の
  `.dsk` (`ni20l2mx.dsk`、`ni11l2mx.dsk`、`nis1l1mx.dsk`)。
  `mx` に入れるものを全部と、大きい辞書を入れる。
- `tkkfep` は、漢字を表示できる機種だけ (MB-S1 と BML3 には入れない)。
  Level 1 では自動で始めず、使う人が打って始める。
  Level 2 では、大きい辞書の `kkfep` に差し替えられる。

nitrosix9 (仮) は `mx` と同じように足したもの 1 種類だけで、名前は `mix`
(`nx11mix.d77`、`nx20mix.d77`、`nxs1mix.d77`)。`nxs1mix` は OS-9 拡張カードを
付けた MB-S1 用。7z は、NitrOS-9 と同じ機種のものに入れる。

FM-11 の `bt`、`mx` とホスト側イメージには、ハードディスクを
起動ディスクにするためのファイルを `HD` フォルダに入れる。

### MS-DOS / EDR-DOS の内容

- `wddv` / `xtdv`: `base` から使う頻度の低いものを抜き、dskimg
  (FORMAT と SYS も)、dw、infozip (zip / unzip)、kkfep (辞書)、vz を足す。
  - dw はデフォルトで組み込み、起動時に有無を調べる。
  - vz は vzibmj、vzax、vzus、vmap、zcopy と、そのライセンス。
  - 2HD 版は、infozip を入れるために vzus と使うことの少ない DOS の
    コマンドを抜く。
  - 2D 版は 3 枚組。2 枚目は vz と辞書 (ドライブ 1 に入れて使う)、
    3 枚目は FORMAT、SYS、dskcpy、unzip (zip は入らない)。

## 例外

- `md11xtdv` だけは生イメージ `md11xtdv.img` も作る。
- 2D 版の `md10` `ed10` は `base` と `dwbt` だけ作る
  (`md10base` `md10bas2` `md10dwbt`、`ed10base` `ed10bas2` `ed10dwbt`)。
  ほかの 2D 版は作る手段だけ残す (MS-DOS は `cmds\mkdisks.ps1 -Set disks2d`、
  EDR-DOS は `cmds\build.bat -All2d`)。

## 置き場

- できたイメージは `dist/機種/` に置く。
- 配るための 7z は `package/` に置く
  (環境変数 `FM711MISC_PACKAGE` で変えられる)。
  NitrOS-9 は `sh cmds/nitros9.sh package`、
  MS-DOS と EDR-DOS は `cmds\package.bat` が作る。

| 機種フォルダ | 機種                               |
|--------------|------------------------------------|
| `fm11ad`     | FM-11 の NitrOS-9、nitrosix9 (仮)  |
| `fm11bs`     | FM-11 の MS-DOS、EDR-DOS           |
| `fm7`        | FM-7 の系列すべて (`77` `7a` `20`) |
| `mb-s1`      | MB-S1 (`s1`)、BML3 (`l3`)          |
