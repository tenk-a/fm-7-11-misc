# romsave のビルド

Linux か WSL:

```
make -C bld dos ipl6809 nitros9
```

| 対象      | できるもの                                       | 要るもの                               |
|-----------|--------------------------------------------------|----------------------------------------|
| `dos`     | `bin/dos/` の `*.COM` と `romdisk`               | cc、nasm                               |
| `ipl6809` | `bin/ipl6809/` の `romdisk6809` と `rs232test`   | cc、as63 のソース (`AS63SRC=`)         |
| `nitros9` | NitrOS-9 用の `saverom`                          | as63 と NitrOS-9 のソース (`NITROS9=`) |
| `tools`   | `build/tools/` の `mkromdisk` と `mkromdisk6809` | cc                                     |

ディスクは `.2hd` (生イメージ) と `.d77` の両方ができる。

FLEX 用:

```
as63 -8 -x=flex -o=SAVEROM.CMD src/flex/SAVEROM.TXT
```

Windows で MS-DOS 用だけを作るときは `bld\build_dos.bat`
(nasm と MinGW-w64 の gcc を PATH に置く)。

`make -C bld test` は、ソフトウェア 8086 (Unicorn) の上で
MS-DOS 用のプログラムを確かめる。
