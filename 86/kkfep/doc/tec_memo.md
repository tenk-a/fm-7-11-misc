# kkfep (MS-DOS / EDR-DOS 版) の内部

設計全体は [doc/kkfep.md](../../../doc/kkfep.md)、
辞書と C の参照エンジンは [tools/kkdic](../../../tools/kkdic)。

## 常駐

- `KKFEP.SYS` はデバイスドライバ。`KKFEP.COM` は同じものを常駐プログラムに
  したもので、自分のデバイスヘッダを NUL の後ろにつなぐ。
  MS-KANJI API は .SYS と同じに使える。
- 機種は、FM-11 のシムの有無 (INT 11h の先頭 + 2 の `FM11SHIM`) で見分ける。
  シムが無ければ PC/AT として動く。

## 辞書の置き方

- EMS があれば、辞書のブロックを入るだけ EMS に置く。
  残りは 64 ブロック以下なら通常メモリ、それより多ければディスクから読む
  (読めないドライブなら通常メモリ)。
- 通常メモリに残るのは本体、見出しと索引 (約 2KB)、読み置き (1KB × n)、
  ディスクから読むときのクラスタの表だけ。
- EMS: LIM EMS (EMM386 など) のブロックは、
  要るたびに物理ページ 0 に貼って読み置きに 1KB 写し、
  元の貼り方に戻す (INT 67h AH=47h / 48h)。
  ほかに EMS を使うプログラムがあっても壊さない。
  FM-11 シムの EMS (XT 構成、約 144KB) は貼り替えができないので、
  ページフレームに並べて貼ったまま直接読む。
- `/H` (FM-11 の KKFEP.COM): 本体、見出し、索引の分の EMS ページも取り、
  辞書の後ろのページに常駐部を丸ごと写して、そちらで動かす。
  INT 16h とデバイス `MS$KANJI` も EMS の側を指す。
  通常メモリに残るのは PSP だけ。
  辞書が EMS に入りきらないときは写さず、いつもの置き方になる。
- ディスク: 変換中に要るブロックを INT 13h で直接読む
  (常駐前に FAT からファイルのクラスタの並びを求める)。
  ドライブは A:〜D: (BIOS のドライブ 0〜3) の FAT12 / FAT16 だけ。
  PC/AT では A: B: (フロッピー、BIOS 0 / 1) だけ。

## 表示

カーソル位置に未確定文字を直接出す (別行の窓は無い)。
カーソルから行末 - 1 桁までに収め、はみ出す分は注目文節が見える範囲を出す。

- FM-11 の FM モード: INT 10h AH=0F6h (fmstr)。
- FM-11 のテキスト VRAM: 直接書く。
- PC/AT: DOS/V なら INT 10h AH=0FEh の仮想 VRAM に書いて AH=0FFh で知らせる。
  そうでなければ B800h に直接書く。
- PC-98: テキスト VRAM に直接書く (A000h に文字、A200h に属性)。
  漢字は JIS で 2 桁。カーソルは INT 18h AH=13h。

## キー

- FM-11 と PC/AT は INT 16h をつなぐ。入/切のキーは `/K:hhhh` の値
  (INT 16h の AX) と比べる。
- PC-98 は INT 18h AH=00h / 01h をつなぐ。f･6〜f･10 (走査 67h〜6Bh)、
  矢印 (3Ah〜3Dh) は AT と同じキーに直す。
  BS、ESC、ENTER、カナ (A1h〜DFh) はそのまま。
  `/K:hhhh` は INT 18h AH=00h の AX (XFER `3500`、SHIFT+XFER `A500`、
  CTRL+XFER `B500`)。
  CTRL+XFER は IO.SYS の「16進」入力の切り替えでもあるが、
  KKFEP98 が先に取るので、常駐中は 16進 入力に入らない。

## PC-98 の CON

PC-98 の IO.SYS の CON は、
キーから来た 80h〜9Fh と E0h〜FFh の文字を捨てる。
INT 18h で Shift_JIS を返しても 1 バイト目が届かないので、
KKFEP98 は自分の `CON` デバイスを NUL の後ろにつなぎ、
SYSVARS と SFT の CON をそれに替える。確定した文字はこの CON から返し、
それ以外は元の CON に渡す。

辞書は EMS と通常メモリだけ (上限は 0:0501h のメモリ量 - 64KB)。
ディスクから直接読む方式 (INT 1Bh) は無い。

## API

- MS-KANJI API: デバイス `MS$KANJI`、IOCTL 読み出し (4402h, 4 バイト) で入口。
  KKAsk、KKOpen、KKClose、KKMode (GET/SET ON OFF)。KKInOut は -1。
- $IAS: INT 16h AH=13h (AL=0 設定 / 1 取得、DX bit7 = 変換 ON)、
  AH=14h (表示の状態、記録だけ)。
