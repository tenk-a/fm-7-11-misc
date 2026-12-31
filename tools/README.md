# tools

| フォルダ         | 内容                                                         |
|------------------|--------------------------------------------------------------|
| `dskimg/`        | フロッピーディスクとイメージの読み書き (DOS、Windows、Linux) |
| `dskcnv/`        | イメージのファイルの取り出し、イメージの作成と変換           |
| `msdosImg2file/` | MS-DOS と X68000 Human68k のイメージからファイルを取り出す   |
| `basicImg2file/` | F-BASIC と N88-BASIC のイメージからファイルを取り出す        |
| `os9img2file/`   | OS-9 のイメージからファイルを取り出す                        |
| `d77img/`        | 生イメージと D77 (D88) イメージの相互変換                    |
| `mkdwdisk/`      | FAT12 のイメージを作る (FM-11 の MS-DOS の DriveWire 用など) |
| `drivewire-svr/` | DriveWire のホスト                                           |
| `kkdic/`         | かな漢字変換 kkfep と tkkfep の辞書を作る                    |
| `pktping/`       | MS-DOS で LAN ボードとパケットドライバの動作を確かめる       |
| `tf/`            | ファイラ (Windows、Linux、Mac の端末と Windows の GUI)       |
| `common/`        | 共有のソース                                                 |

使い方は各フォルダの `README.md`、ビルドは `doc/build.md`。

## まとめてビルド

```
sh allbuild.sh        Linux、macOS、WSL
allbuild.bat          Windows (MinGW-w64 の gcc と cmake)
```

できた実行ファイルは、リポジトリの `cmds/` に集まる
(`dskcnv` に入った `msdosImg2file`、`basicImg2file`、`os9img2file`、
`d77img`、`mkdwdisk` は除く)。
集めるだけなら `sh init.sh` か `init.bat`。

DOS 用の `dskimg` と `pktping` は、それぞれのフォルダで作る。

## ライセンス

zlib License ([LICENSE](LICENSE))。  
`drivewire-svr` と `os9img2file` は、それぞれの `README.md` も参照。
