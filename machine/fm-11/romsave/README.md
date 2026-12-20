# FM-11 の ROM を保存する

FM-11 の実機の ROM を、エミュレータで使うためにファイルに保存するツール。

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。  
**動作確認はエミュレータだけ。**

| 名前                      | 動かす所              | 保存するもの         |
|---------------------------|-----------------------|----------------------|
| `dos/romdisk.d77`         | 8088 で起動 (OS 不要) | 8088 BIOS、サブ ROM  |
| `dos/SAVEBIOS.COM`        | MS-DOS                | 8088 BIOS            |
| `dos/SAVESUB.COM`         | MS-DOS                | サブ ROM             |
| `ipl6809/romdisk6809.d77` | 6809 で起動 (OS 不要) | ブート ROM、サブ ROM |
| `saverom`                 | NitrOS-9 Level 1      | ブート ROM、サブ ROM |
| `SAVEROM.CMD`             | FLEX                  | ブート ROM、サブ ROM |

`romdisk6809` は、エミュレータでも未確認。
漢字と ANK のフォント ROM は保存できない。

ビルドは [doc/build.md](doc/build.md)、
しくみは [doc/tec_memo.md](doc/tec_memo.md)。

## 起動ディスクで保存する

1. `romdisk.d77` か `romdisk6809.d77` を 2HD のディスクに書く。
   書き込み禁止にはしない。
2. ドライブ 0 に入れ、8088 か 6809 のモードで起動する。
3. 1〜2 分で `DONE. TURN OFF THE POWER.` と出たら、電源を切る。
4. ディスクを読んでイメージ (d77) にし、ROM を取り出す。

   ```
   mkromdisk extract IMAGE.d77 DIR
   mkromdisk6809 extract IMAGE.d77 DIR
   ```

`BIOS86.ROM` か `BOOT_11.ROM` と、`SUBSYS11.ROM` ができる。

## MS-DOS で保存する

```
SAVEBIOS [file [kb]]      既定は BIOS86.ROM、4KB
SAVESUB [file]            既定は SUBSYS11.ROM
```

## NitrOS-9、FLEX で保存する

```
saverom b boot_11.rom     ブート ROM
saverom s subsys11.rom    サブ ROM
```

FLEX のファイルは 252 バイト単位になるので、取り出した後に
ブート ROM は 4096 バイト、サブ ROM は 20480 バイトに切る。

## RS-232C を確かめる

- `dos/RS232T.COM`: 受けた文字を画面とホストに返す。
  `RS232T D` は DriveWire のホストの応答を確かめる。
- `ipl6809/rs232test.d77`: 6809 で起動する、同じ目的のディスク。
  ホストの端末ソフト (8N1) に `FM11 RS232 TEST READY` と出れば送信、
  ホストから送った文字が画面に出れば受信が通っている。
