# pktping

MS-DOS で、LAN ボードとパケットドライバが動いているかを確かめるツール。
TCP/IP ソフトなしで、ARP と ping をやり取りする。

実装・作業は AI (主:Claude code、副:codex) まかせ。

## 使い方

```
pktping 自分のIP 相手のIP [秒数] [パケットドライバの割り込み番号(16進)]
```

秒数の既定は 20、割り込み番号の既定は 60。
先にパケットドライバを常駐させておく。例 (LGY-98、I/O 10D0h、IRQ 5):

```
LGYPKT 0x60 5 0x10D0
PKTPING 192.168.98.2 192.168.98.1 30
```

相手に ARP と ping を送り、動いている間は相手からの ping にも答える。
終わりに、送った数と返事の数を表示する。

- `ARP reply yes` なら、送受信とも動いている。
- 自分の ping に返事がないのは、相手が ping を拒否していることが多い
  (Windows のファイアウォールの既定)。

PC-98 (Neko Project 21/W の LGY-98) で確かめた。

## ライセンス

zlib License
