# vgafont16 (public domain のフォント)

`vgafont16.inc` は SeaBIOS の `vgasrc/vgafonts.c` にある 8x16 の CP437 フォント `vgafont16` (256 文字 × 16 バイト) を NASM の `db` 行にしたもの。FMGX.COM が外字として登録する。

- 出どころ: SeaBIOS `vgasrc/vgafonts.c` (https://github.com/coreboot/seabios、コミット 2f2ec113beac2b9b1614a25a0992b03bf599eac5)
- ライセンス: public domain のフォント。vgafonts.c 内の記述は「fntcol16.zip より。パッケージは (c) Joseph Gil、個々のフォントは public domain」。ここで使うのはフォントのデータだけ。
- 作り直し: `g++ -O2 -o build/vgafont tools/vgafont.cpp` の後 `build/vgafont vgafonts.c thirdparty/vgafont16/vgafont16.inc`
