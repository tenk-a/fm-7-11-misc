# nitrosix9 (仮) 技術メモ

## 構成

| 場所        | 中身                                                                                 |
|-------------|--------------------------------------------------------------------------------------|
| `src/sysgo` | 起動の最後に動くモジュール                                                           |
| `src/etc`   | `/etc` に入るもの                                                                    |
| `src/disk`  | イメージの根に入る `README` (日本語、イメージでは Shift-JIS)、`README.en`、`LICENSE` |
| `bld`       | ビルド。`nx機種.mak` が機種ごと、`disk.mak` が共通の部分                             |

`sh` と UNIX のコマンドは `nitros9prog/unixtools`
(内部は `nitros9prog/unixtools/doc/tec_memo.md`)。

NitrOS-9 のファイルは入っていない。ビルドのとき NitrOS-9 のレシピ
(`recipes/fm11/l2_2hd_dw`、`recipes/fm7av/l2dw_2dd`、
`recipes/mbs1/mbs1l2.mak`) を
取り込んでカーネルと OS9Boot を作る。ファイルシステムは自前で作る。
まずディスクの中身をフォルダ (`bin/nx11mix/` など) に集め、
そのフォルダの全部をイメージに写す。

## 起動

1. NitrOS-9 のカーネルが `/dd/sysgo` を動かす。
   NitrOS-9 の `sysgo` と違うのは、次の 2 から 4 だけ。
2. 実行ディレクトリを `/dd/bin`、データのディレクトリを `/dd` にする。
3. `sh /dd/etc/rc` を動かして終わりを待つ。
4. `login` を動かし、終わるたびにまた動かす。
5. `login` は利用者の番号を替え、ホームに移って `sh -l` に替わる。
   `sh -l` は初めに `/etc/profile` を読む。

OS の改造は無い。FM-11 と MB-S1 には NitrOS-9 にある `/nil` のドライバを
OS9Boot に足している (`/dev/null` のため)。
コンソールは漢字の入ったドライバ (`scfm11k`、`scfm7k`。
MB-S1 は漢字の無い `scmbs1`)、
DriveWire は `rbdw` と `/x0` `/x1`、仮想シリアルの `/n` `/n1`-`/n6`。

MB-S1 は OS-9 拡張カードで Level 2 を動かす。ディスクの初めの
1 シリンダ (256 バイトのセクタ 52 個) に IPL とカーネルを置き、
その後ろがファイルシステム。DriveWire は MC6850 用の `dwio_mbs1` を使い、
仮想シリアルのドライバ `scdwv` は FM77AV と共通。
`bld/nxs1.mak` は `NX9DIC` (かな漢字の辞書) を決めていないので、
`disk.mak` は `tkkfep`、`kkfep` と辞書を入れない。

FM-11 のハードディスクは、ドライバ `rbfm11d` と `/w0` `/w1`。
`/hd` の OS9Boot は `/dd` が `/w0` のもので、
`install` が `/W0/OS9Boot`、カーネルを `/W0/OS9Kernel` に写し、
`hdboot` が IPL を書く。どちらも 1 続きに置く必要があるので、
初期化した直後に写す。

NitrOS-9 のコマンドのうち、UNIX のコマンドと働きが重なるものは
`bld/disk.mak` の `OS9GONE` で外す。
