# kkfep (MS-DOS / EDR-DOS 版) のビルド

## ツール

Windows の NASM (PATH に置く)。
変換表 `build/kktab.inc` と辞書は `tools/kkdic` のツール
(`tools/kkdic/bin/kkgen` など) が作る。先に `tools\kkdic\bld\build.bat`。

## ビルド

```
bld\build.bat # bin\KKFEP.SYS KKFEP.COM KKFEP98.SYS KKFEP98.COM KKTEST.COM
              # KKFEP.TXT KKDIC.DIC KKD128.DIC KKD96.DIC KKD64.DIC KKD32.DIC
              # KKDIC.TXT KKDMAX.DIC KKDMAX.TXT
```

検査は Linux の make、nasm、cc と DOSBox-X で行う。

```
cd src
make          # ../bin/KKFEP.SYS KKFEP.COM KKFEP98.SYS KKFEP98.COM KKTEST.COM
              # KKFEP.TXT KKDIC.DIC KKD128.DIC KKD96.DIC KKD64.DIC KKD32.DIC
              # KKDIC.TXT KKDMAX.DIC KKDMAX.TXT
make test     # tests/run.sh: KKTEST.COM (DOSBox-X) と kkref の出力を比べる
DIC=../bin/KKDMAX.DIC sh tests/run.sh   # 辞書を替えて
```

PC-98 用の `KKFEP98.SYS` / `KKFEP98.COM` は、同じソースを `-DPC98` で作る。

## 検査

- `make test` は tools/kkdic の検査のキー列 (`conv.txt`)、`tests/extra.txt`、
  学習付きの `tests/learn.txt` を KKTEST.COM と `kkref -b` の両方に通し、
  出力が一字違わず同じことを見る。
  辞書をメモリに置く回、ファイルから読む回 (読み置き 2 ブロック)、
  EMS に置く回 (全部、3 ページ + メモリ、3 ページ + ファイル) を回す。
- KKTEST.COM の引数は `K` (学習を持ち越す)、
  `Dn` (ファイルから読む、読み置き n)、
  `E[n]` (EMS を n ページまで使う。EMS が取れなければ失敗)。
- INT 13h で読む部分 (kkdisk.asm) は、FM-11 のエミュレーターか、
  DOSBox-X で `imgmount` したフロッピー (A:) で見る。

### FM-11 (エミュレーター Fm11.exe)

`86/MS-DOS/v4.0-FM11` の cmds を使う。

```
CFG='DOSV AX' sh test/mkimg.sh                 # ../build/kkfep.2hd
NODIC=1 DIC='C:\KKDIC.DIC' sh test/mkimg.sh    # 辞書は 2 台目の 2D から
```

```powershell
test\run.ps1 -Name t1 -ImgD build\kkdic.2d -Steps @('2026-12-05\r','\r',
    'vk:79','kanji',' ','shot')
```

- `mkimg.sh` の変数は CFG (既定 `XT AX`)、DIC、NODIC、OPT、MORE、
  COM=1 (INSTALL=KKFEP.COM)、NOFEP=1 (手で起動)。
- `run.ps1` の手順は文字列 (`\r` は ENTER)、`vk:hh,..` (仮想キー 16 進)、
  `wait:N`、`shot` (build/shot/名前-n.png)。
- カナキーは U+00A1〜U+00DF の文字を送ると A1h〜DFh で届く
  (例 `-join ([char[]](0xB6,0xDD,0xBC,0xDE))` = ｶﾝｼﾞ)。
- 2D の辞書のディスクは
  `../fm11bios/cmds/mkfm11dos blank2d ../build/dic2d.2d ../bin/KKDIC.DIC
  ../bin/KKDIC.TXT` で作る。

### PC/AT の DOS/V (DOSBox-X、`dosv=jp`)

```
sh test/dosv.sh                      # KKFEP /ON のあと KKAT kanjihenkan_
                                     # (_ = SPACE)
KEYS=kanjihenkan__ OPT='/ON /D' sh test/dosv.sh
# EMS あり、辞書を替えて
EMS=true DIC=KKDMAX.DIC KEYS=watashinonamaehayamadadesu_ sh test/dosv.sh
```

`KKAT.COM` (`test/kkat.asm`) はキーを INT 16h AH=05h で入れて INT 16h で読み、
`未確定の間の確定|カーソル行の仮想 VRAM|ENTER 後の確定` を
`../build/dosv/KKAT.TXT` に書く。`KKFEP: dictionary C:\KKDIC.DIC` と
`|漢字変換   …|漢字変換` が出れば良い。
DOSBox-X には `DEVICE` が無いので、この方法で KKFEP.SYS は試せない。

### PC-98

PC-98 のエミュレーターで MS-DOS を起動し、`KKFEP98.COM` (AUTOEXEC.BAT) と
`DEVICE=KKFEP98.SYS` の両方を見る。
`ECHO ` CTRL+XFER `kanjihenkan` SPACE ENTER `Windows` ENTER CTRL+XFER `>O1.TXT`
ENTER で、O1.TXT が `漢字変換Ｗｉｎｄｏｗｓ` になれば良い。
EMS は `DEVICE=HIMEM.SYS` `DEVICE=EMM386.EXE` を入れた CONFIG.SYS で見る
(KKDIC.DIC で EMS 290KB、常駐 35KB)。

## フォルダ

    LICENSE          KKFEP 本体のライセンス (zlib)
    src/kkfep.asm    デバイスヘッダ、MS-KANJI 入口、
                     INT 16h (PC-98 は INT 18h と CON)、表示、INIT
    src/kkeng.asm    変換エンジン (tools/kkdic/src/kkeng.c と同じ手順)
    src/kkload.asm   辞書の読み込み、
                     ブロックの場所 (EMS、通常メモリ、ディスク) と読み置き
    src/kkdisk.asm   辞書のブロックを INT 13h で直接読む (KKFEP のみ)
    src/kktest.asm   KKTEST.COM (エンジンの検査)
    src/tests/       検査用のキー列と run.sh
    test/            FM-11 用の起動イメージ作り (mkimg.sh) と操作 (run.ps1)、
                     DOS/V の検査 (dosv.sh、kkat.asm)
