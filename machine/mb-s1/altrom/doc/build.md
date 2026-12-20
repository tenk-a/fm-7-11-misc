# 代替 ROM のビルド

[as63](https://github.com/tenk-a/as63) を使う。

```
sh src/build.sh
```

`bin/` にできる。as63 が PATH に無いときは
`AS=/path/to/as63 sh src/build.sh`。  
`S1IPL.TXT` の `TFR B,U` には警告が出る。

## しくみ

- ドライブ 0 のトラック 0 のセクタ 1-2 を `$0100` へ読んで実行する。
- コードは `$F000-$FFFF` の 4KB。残りは `$FF`
  (`L3BAS.ROM` の先頭は `$C4 $5C`)。
- `$F000` の `DREAD` は、1 セクタを読む。起動した OS からも使える。
