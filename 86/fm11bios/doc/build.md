# fm11bios のビルド

## ツール

Windows の NASM、MinGW-w64 の g++、as63 (6809 のアセンブラ)。
どれも PATH に置く (リポジトリの `cmds\env.bat` を呼ぶと入る)。

## ビルド

```
bld\build.bat
```

- サブ CPU の 6809 ルーチン (`src/*.s09`) を as63 で組み立て、
  NASM が取り込む `src/*eng.inc` にする (中身が変わったときだけ書き直す)。
  CP437 の変換表 `src/fmcp437.inc` も `tools/gen_cp437.cpp` から作る。
- 起動ディスク用のシム (`bin/unified/`)、`bin/dos/`、
  `bin/boot/edrboot.bin`、`bin/test/` の `KEYT.COM` `FMC.COM`、
  `cmds/mkfm11dos.exe` を作る。
- シムの既定の構成は `bld\build.bat -Cfg 0|1|2` (既定 2)。

次の表の make は、Linux の make、nasm、g++ で作るとき
(定義を変えたシム、試験用のプログラム)。
6809 のルーチン (`src/*.s09` は `make gen09`、`test/asm/*.s09`) には
as63 も使う。

| 出力                   | 中身                                                                                  | make                              |
|------------------------|---------------------------------------------------------------------------------------|-----------------------------------|
| `bin/unified/`         | `fmboot.bin` `fmboot2d.bin` `fmboothd.bin` `fmbios.bin` (起動ディスク用)              | `u`                               |
| `bin/<名前>/`          | 任意の定義で作ったシム                                                                | `shim NAME=名前 CONFLAGS="-D..."` |
| `bin/dos/`             | `FMDW.SYS` `FMANSI.SYS` `DWTIME.COM` `FM11MODE.COM` `FMNLS.SYS` `FMGX.COM` `FMHD.SYS` | `progs`                           |
| `bin/boot/edrboot.bin` | EDR-DOS のブートセクタ                                                                | `progs`                           |
| `bin/test/`            | `test/asm/*.asm` → `.COM`                                                            | `tools`                           |
| `cmds/mkfm11dos`       | 起動ディスクのイメージを作るツール                                                    | `progs`                           |

- `bin/dos/FMHDFMT.STB` も `progs` が作る。`FMHDFMT.COM` の前半で、
  各 DOS の側が `mkfm11dos hdfmt` でハードディスクの起動部を後ろに
  つないで `FMHDFMT.COM` にする。2D の起動ディスク (dwbt を除く) には、
  つながないものを `FMHDFMT.COM` として入れる。
- `make win` で Windows 用の `cmds/mkfm11dos.exe` を作る
  (mingw-w64 の g++。変数 `WCXX` で変えられる)。
- シムの定義 (`CONFLAGS`): `-DUNIFIED -DDEFCFG=0|1|2 -DVRAMTOP=640` に、
  セクタ長 `-DSEC1024` / `-DSEC512` (なしは 256)。
  `-DCON_SERIAL` (RS-232C だけ)、`-DTRACE` など。
  `-DSERCON` で `REM FM11=... SERIAL` (RS-232C をキーボードと画面にする) が
  入る。既定のビルドには入らない。
  構成を決め打ちにした版 (`-DVRAM_IBM` など) も `shim` で作れる。
- 6809 ルーチン (`src/*.s09`) を変えたら `make gen09` の後に make。
  CP437 の表は `make cp437`。
- ディスクイメージは各 DOS の側が作る
  (MS-DOS: `86/MS-DOS/v4.0-FM11` の `cmds\mkdisks.ps1`、
  EDR-DOS: `86/edrdos/fm11` の `cmds\build.bat`)。
  どちらも `bld\build.ps1` を呼ぶ。

## フォルダ

- `src/` ソース
  - `fmboot.asm` ステージ 0 (先頭トラックの 512 バイト)、
    `fmboothd.asm` ハードディスク用のステージ 0
  - `fmbios.asm` BIOS シム。`fmvram.asm` `fmems.asm` `fmkj.asm` `fmcon.asm`
    `fmmed.asm` `fmhdd.asm` `fmhdinit.asm` `fmkey.asm` を取り込む。
    `*.s09` はサブ CPU の 6809 ルーチンで、`*eng.inc` はその生成物
  - `edrboot.asm` EDR-DOS 用のブートセクタ、
    `fmtest.asm` シムのデバッグ用ブートセクタ
  - `fmansi.asm` `fmdwsys.asm` `dwtime.asm` `fm11mode.asm` `fmnls.asm`
    `fmgx.asm` `fmhdsys.asm` `fmhdfmt.asm`
    DOS のコマンドとドライバ
- `tools/` ホスト側: `mkfm11dos.cpp` (起動ディスクのイメージを作る)、
  `gen09.sh` (6809 ルーチン → `*eng.inc`)、`gen_cp437.cpp` (`fmcp437.inc`)、
  `vgafont.cpp` `shnmfont.cpp` (フォント → `thirdparty/*/*.inc`)
- `thirdparty/vgafont16/` FMGX.COM が使う 8x16 の CP437 フォント、
  `thirdparty/shinonome16/` 同じく ¥ ‾ と半角カナ (どちらも public domain。
  出どころは各 README.md)
- `test/` 試験用のプログラムとディスク作り (下)
- `bin/` 成果物、`build/` 途中の作業

## 試験用のディスク

`test/asm/` は FM-11 の上で動かす試験プログラム (`make tools`)。
次のスクリプトが、それらを載せた起動ディスクを作る。

- `test/mkperf.sh [SHIMDIR] OUT.d77`: 表示の計測。
  `TM.COM` (`TM コマンド` で時間を A:\RES.TXT に足す)、
  `VCLS.COM` (表示と消去)、`VSCR.COM` (窓スクロール)、
  `VPOL.COM` (INT 10h の読み出し連打)、`ATIME.COM` `KTIME.COM` (描画) と、
  437 / AX EX / AX BS / FM / FMGX を順に測る `RUN.BAT` が入る。
  SHIMDIR の既定は `bin/unified`。別のフォルダのシムと比べるときに渡す。
- `test/mkansi.sh md|ed OUT.d77`: FMANSI.SYS の試験 `ESCT.COM` (ESC の並び)、
  `FFT.COM` (`$FF` の命令) と、キーの試験 `KEYS.COM`
  (押したキーの AH:AL とシフト状態) が入る。
- `test/mkio.sh [-s 1024|512|256] [SHIMDIR] OUT.d77`:
  ディスクとコンソールの計測。
  起動すると自分で測り (DIR、TYPE、160KB の COPY の読み・書き、VPOL、TTYT)、
  結果の RES.TXT を画面に出す。値は TM のティック (54.9 ms)。
  TTYT は 16 進で、テレタイプ 200 行のティック、VRAM 直書き 20 画面のティック、
  その flush の PTM カウント (103 us)。
- `test/mkkeyt.sh OUT.d77`: キーボードのポートを見る `KEYT.COM` のディスク。
