# shinonome16 (public domain のフォント)

`shnm16.inc` は東雲フォント 16 ドットの半角 (JIS X 0201) から、`5Ch` (¥)、`7Eh` (‾)、`A1h-DFh` (半角カナと記号) の 8x16 を NASM の `db` 行 (コード 1 バイト + 16 ラスタ) にしたもの。FMGX.COM が AX / DOS/V 用の外字に使う。

- 出どころ: 東雲フォント `16/hankaku/font_src_diff.bit` (https://github.com/code4fukui/shinonome-font、コミット 053b21e0a11ef5799c1ea3cefc374763add80617。元は efont の東雲フォント)
- ライセンス: public domain のフォント。同梱の LICENSE (東雲フォントライセンス) に「すべて Public Domain」、ファイル内に原作者 Yasuyuki Furukawa (Public Domain) とある。リポジトリの README.md は MIT と書くが、フォントは LICENSE に従う。
- 作り直し: `g++ -O2 -o build/shnmfont tools/shnmfont.cpp` の後 `build/shnmfont font_src_diff.bit thirdparty/shinonome16/shnm16.inc`
