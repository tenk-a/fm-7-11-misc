# drivewire-svr

DriveWire 4 のホスト (サーバ)。
FM-7 / FM-11 系の NitrOS-9 (rbdw、dwtime、scdwv の /N1 ...)、
FM-11 の MS-DOS (FMDW.SYS、DWTIME) の DriveWire ディスク、
時刻、仮想シリアルに使う。

ライセンス: zlib License (一部は Boost Software License 1.0)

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
  -s, --serial-port DEV   シリアル: COMn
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

- 例: `drivewire-svr -s COM5 -b 9600 -0 dw.img`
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
