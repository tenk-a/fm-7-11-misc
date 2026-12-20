# nitrosix9 (仮)

nitrosix9 (仮)は、NitrOS-9 Level 2 を UNIX 風のフォルダ構成にし、
UNIX 系コマンドに差し替えたディストリビューションのお試しです。  

実装・作業の大半は AI (主:Claude code、副:codex) まかせ。

uni*ぽく --ix をつけたら こうなった…… 
大昔の uni+ に近いノリのつもりだけれど。  
本家 NitrOS9 とは関係のない試し見なので、勘違いしないでやってください。

## 対応機種

| イメージ      | 機種                              | ディスク |
|---------------|-----------------------------------|----------|
| `nx11mix.d77` | FM-11                             | 2HD      |
| `nx20mix.d77` | FM77AV20 / AV40 / AV40EX / AV40SX | 2DD      |
| `nxs1mix.d77` | MB-S1 (OS-9 拡張カードと拡張 RAM) | 2HD      |

## 使い方

ディスクをドライブ 0 に入れて起動し、`login:` に `root` か `user` と入れる
(パスワードは無い)。時計の無い機種では、起動のとき日付と時刻を聞いてくる。
MB-S1 は EmuB-S1 用で、代替 ROM と OS-9 拡張カードが要る。

`sh` と UNIX 風のコマンド、NitrOS-9 のコマンドが入っている。
FM-11 と FM77AV では、かな漢字変換 `tkkfep` も動く
(大きい `kkfep` に替えられる)。
FM-11 はハードディスクにも入れられる。DriveWire でホストのディスクイメージも
使える。

```
$ ls -l /etc
$ man ls
```

詳しくは [doc/usage.md](doc/usage.md)。ビルドは [doc/build.md](doc/build.md)。

## ライセンス

- nitrosix9、`sh` と UNIX のコマンド、`tkkfep`、`kkfep`: zlib License。
  Copyright (C) 2026 9dOS Project。
- かな漢字の辞書: 元の pubdic+ の許諾に従う
  (`/sys/tkkdic.txt` `/sys/kkdic.txt`)。
- NitrOS-9: [The NitrOS-9 Project](https://github.com/nitros9project/nitros9)
  のもの。移植のソースは [tenk-a/nitros9](https://github.com/tenk-a/nitros9)。
