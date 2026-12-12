# pktping

MS-DOS で、LAN ボードとパケットドライバが動いているかを確かめる小さなツール。
TCP/IP ソフトなしで、ARP と ping (ICMP echo) だけをやり取りする。

ライセンス: zlib License

```
pktping 自分のIP 相手のIP [秒数] [パケットドライバの割り込み番号(16進)]
```

- 秒数の既定は 20、割り込み番号の既定は 60。
- 先にパケットドライバを常駐させておく。例 (MELCO / Buffalo LGY-98、I/O 10D0h、
  INT1 = IRQ 5):
  ```
  LGYPKT 0x60 5 0x10D0
  PKTPING 192.168.98.2 192.168.98.1 30
  ```
- 動いている間に行うこと:
  - 相手の MAC アドレスを ARP で問い合わせ、分かったら ping を 4 回送る。
  - 自分あての ARP と ping に応答する
    (相手側から `ping 自分のIP` で確かめられる)。
- 終わりに、ARP 応答の有無、送った ping と返事の数、
  応答した ARP と ping の数を表示する。

## 見方
- `ARP reply yes`: 送受信とも動いている。
- 相手からの ping に応答した数が増える: IP の往復も動いている。
- 自分が送った ping に返事がない: 相手が ping を拒否していることが多い
  (Windows のファイアウォールの既定)。

## 対象
機種に依存しない (DOS の機能とパケットドライバの API だけを使う)。
確認したのは PC-98 (Neko Project 21/W の LGY-98、NEC MS-DOS 6.2)。

## ビルド
Open Watcom。`src\build.bat` で `bin\pktping.exe` ができる。

## その他
実装・作業は AI (主:Claude code、副:codex) まかせ。
