# drivewire-svr

DriveWire 4 のホスト (サーバ)。
FM-7 / FM-11 系の NitrOS-9 (rbdw、dwtime、scdwv の /N1 ...)、
FM-11 の MS-DOS (FMDW.SYS、DWTIME) の DriveWire ディスク、
時刻、仮想シリアルに使う。
C++20。

ライセンス: zlib License (汎用部品のソースは Boost Software License 1.0)

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

- ディスク (READ / READEX / WRITE と再送、ドライブ 0-255)、
TIME、PRINT、RESET / INIT / TERM / GETSTAT / SETSTAT / NOP。
DWINIT には 4 を返す。
- 仮想シリアル: チャネル 0-14 (SERINIT / SERTERM / SERSETSTAT、
SERREAD / SERREADM、FASTWRITE / SERWRITE / SERWRITEM)。
チャネルごとに仮想モデムがつながる。

## 仮想モデム

開いたチャネルはコマンドの状態から始まる。
1 行 (CR で終わる) ずつ受ける。

- AT コマンド: `ATD host:port` (`ATDT` も。ポートを省けば 23) で
TCP につなぎ `CONNECT`、相手が切れたら `NO CARRIER` でコマンドの状態に戻る。
`ATE` `ATH` `ATI` `ATO` `ATQ` `ATV` `ATZ` `ATSn=v` `ATSn?` `AT&F` `AT&V` `A/`、
`ATB` `L` `M` `N` `X` `&C` などは受けて何もしない。
`+++` はない。エコー (`E1`) は A で始まる行だけ。
- `tcp connect HOST PORT` (`HOST:PORT` も。両方あれば `HOST:PORT`)、
`tcp listen PORT [telnet ...]`、`tcp join N`、`tcp kill N`: 
返事は `OK` か `FAIL 番号 文`。
listen したチャネルには、つながるたびに `N PORT HOST` の行が来る。
connect / join したチャネルは相手が切れると閉じる。
listen のアドレスは 127.0.0.1。
- `tcp connect` の `OK` より前にゲストが書いたものは捨てる。
- `tcp listen` の `telnet` (inetd.conf の `6809 telnet protect banner` の形):
つながったときに `IAC WILL ECHO`、`IAC WILL SGA` を送り、
相手からの IAC の取り決めは取り除いて断る (SGA は受ける)。
CR NUL / CR LF は CR に、ゲストの $FF は IAC IAC にする。
`auth` `protect` `banner` は受けるだけ。
- `dw disk show`、`dw disk insert N PATH`、`dw disk eject N`、`dw net show`、
`dw server status` (語は短くしてよい): `OK` と結果の行の後にチャネルを閉じる。
- `OK` / `FAIL` と接続の知らせの行は CR で終わる
(net.as、inetd が CR まで読む)。
dw の結果の行は CR LF (dw コマンドはそのまま画面に書く)。
閉じたことは SERREAD の状態 (16) で知らせる。


## 使い方

```
drivewire-svr -s DEVICE [-0 IMG] [-1 IMG] [-2 IMG] [-3 IMG] [options]
  -s, --serial-port DEV   シリアル: COMn、/dev/ttyXXX
  -b, --baud BAUD         シリアルの速さ (既定 9600)。8N1、フロー制御なし
  -0..-3, --disk0..--disk3 IMG
                          ドライブ 0-3 のイメージ (256B セクタの並び)
  -r, --read-only         これより後のイメージを読み出し専用で開く
  -t, --timeout MS        1 つの要求の途中で次のバイトを待つ時間 (既定 500)
  -v, --verbose           要求を stderr に出す
                          (-vv でセクタごと、-vvv でバイトも)
  -L, --log               drivewire.log にも書く
  -l, --log-file FILE     FILE にも書く
  -P, --printer FILE      プリンタの出力 (既定 drivewire.prt)
  -h, --help
```

- 例:  
  `drivewire-svr -s COM5 -b 9600 -0 dw.img` (Windows)、  
  `drivewire-svr -s /dev/ttyUSB0 -0 dw.img` (Linux)。
- 長い名前は Swift 版 `drivewire-server` と同じ。  
  `--name=VALUE` の形も使える。
- Ctrl-C で終わる。
- シリアルが開けないときは理由を出す
  (ほかのプログラムが使っている、その名前のポートが無い、など)。
- 書き込みは 1 セクタごとにファイルへ書き出す。  
  書けないイメージは読み出し専用で開く。
- 誤りの返事: 和が違う $F3 (E$CRC、READEX も)、
  読めない (終わりより先も) $F4、
  書けない $F5、読み出し専用 $F2、
  イメージなし $F6。
- 要求の途中で `-t` の間バイトが来なければ、
  その要求を捨てて次の命令を待つ 
  (FMDW.SYS の 0 を 6 つ送る立て直しもこれで揃う)。

## ビルド

```
sh bld/build.sh               WSL: Linux 版、Windows 版 (mingw-w64)、
                              試験 (linux win test を選べる、clean)
bld\build.bat [test]          Windows: MinGW-w64 の g++ と cmake
                              (C:\msys64\mingw64\bin を PATH に)
```

- CMake (3.20 以上)、C++20。
  出力は `bin/` (drivewire-svr、drivewire-svr.exe、dwtest、dwtest.exe)、
  途中のファイルは `build/`。
- 試験 `dwtest` は引数の誤りを確かめた後、drivewire-svr を tcp で起動し
  (`-p PORT`。シリアルの代わりに TCP で待つ、デバッグ用)、
  ゲストの代わりにディスクと仮想シリアルの要求を出して応答とイメージを
  確かめる
   (`ctest`、または `bin/dwtest bin/drivewire-svr [PORT]`。
   PORT+1 から PORT+3 も使う)。
   `dwtest --echo PORT` はエコーサーバになる。
- `src/tests/emu77av.sh [SCENARIO]`: 77AVEMU (FM77AV40) の
  NitrOS-9 (`recipes/fm7av/l2dw_2dd`) をこのホストにつなぎ、
  `src/tests/SCENARIO.txt` を流して画面写しを `build/SCENARIO` に残す
   (WSL、NitrOS9 リポジトリと Mutsu_CUI が要る)。
   `emu77av` はディスク (dwtime、dir、copy、cmp、dcheck)、
   `emu77av_ser` は /N1 の dwterm で `dw disk show`、`ATZ`、`ATDT`
   (6896 のエコーサーバ)。
- `src/tests/coco3.sh [SCENARIO]`: MAME (WSL) の coco3 で NitrOS-9 EOU
   (`68MESSRGB_RTC.VHD`、RGBDOS) を動かし、Becker ポート (tcp 65504) で
   このホストにつなぐ。EOU の dwio_becker、scdwv、
   /N を読み込んでから `coco3_net.txt` を流す: 
   dw、telnet (エコーサーバ、切られて `Connection closed`)、
   inetd に nc で入ってログイン。`build/coco3/` に VHD と
   ROM (coco3.rom、rgbdos_mess.rom を `roms/coco3/`) を置く。
