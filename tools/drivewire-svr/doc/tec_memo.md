# drivewire-svr の技術メモ

## 対応する要求

- ディスク: READ / READEX / WRITE と再送、ドライブ 0-255。
  イメージは 256 バイトのセクタの並び。書き込みは 1 セクタごとに書き出す。
- TIME、PRINT、RESET / INIT / TERM / GETSTAT / SETSTAT / NOP。
  DWINIT には 4 を返す。
- 仮想シリアル: チャネル 0-14 (SERINIT / SERTERM / SERSETSTAT、
  SERREAD / SERREADM、FASTWRITE / SERWRITE / SERWRITEM)。
  チャネルごとに仮想モデムがつながる。

シリアルは 8N1、フロー制御なし。
要求の途中で `-t` の間バイトが来なければ、その要求を捨てる。

| 誤りの返事 | 意味                      |
|------------|---------------------------|
| `$F2`      | 読み出し専用              |
| `$F3`      | 和が違う (E$CRC)          |
| `$F4`      | 読めない (終わりより先も) |
| `$F5`      | 書けない                  |
| `$F6`      | イメージなし              |

## 仮想モデム

開いたチャネルはコマンドの状態から始まり、CR で終わる行を受ける。

### AT コマンド

- `ATD host:port` (`ATDT` も) で TCP につなぎ `CONNECT` を返す。
  相手が切れたら `NO CARRIER` を返し、コマンドの状態に戻る。
- `ATE` `ATH` `ATI` `ATO` `ATQ` `ATV` `ATZ` `ATSn=v` `ATSn?` `AT&F` `AT&V`
  `A/` が使える。`ATB` `L` `M` `N` `X` `&C` などは受けて何もしない。
- `+++` はない。エコー (`E1`) は A で始まる行だけ。

### tcp

- `tcp connect HOST PORT` (`HOST:PORT` も)、`tcp listen PORT [telnet ...]`、
  `tcp join N`、`tcp kill N`。返事は `OK` か `FAIL 番号 文`。
- listen したチャネルには、つながるたびに `N PORT HOST` の行が来る。
  connect / join したチャネルは、相手が切れると閉じる。
- `tcp connect` の `OK` より前にゲストが書いたものは捨てる。
- `telnet` を付けた listen (inetd.conf の `6809 telnet protect banner` の形)
  は、つながったときに `IAC WILL ECHO`、`IAC WILL SGA` を送り、
  相手からの IAC の取り決めは取り除いて断る (SGA は受ける)。
  CR NUL / CR LF は CR に、ゲストの `$FF` は IAC IAC にする。
  `auth` `protect` `banner` は受けるだけ。

### dw

- `dw disk show`、`dw disk insert N PATH`、`dw disk eject N`、`dw net show`、
  `dw server status`。語は短くしてよい。
- `OK` と結果の行を返してチャネルを閉じる。

### 行の終わり

- `OK` / `FAIL` と接続の知らせは CR (net.as、inetd が CR まで読む)。
- dw の結果は CR LF (dw コマンドがそのまま画面に書く)。
- 閉じたことは SERREAD の状態 (16) で知らせる。
