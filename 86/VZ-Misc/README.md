# VZ-Misc

FM-11 の MS-DOS / EDR-DOS のディスクに入れる VZ Editor 1.6 のためのもの。
VZ Editor 本体 (86/VZEditor、github.com/vcraftjp/VZEditor) は変えずに、
そのソースをビルドして、できた COM をディスクに入れる。

| ファイル        | 中身                                                        |
|-----------------|-------------------------------------------------------------|
| `bld/build.ps1` | VZ のビルド (DOSBox-X で MS-DOS 4.0 の MASM、LINK、EXE2BIN) |
| `src/AXFM.DEF`  | FM-11 用の定義 (`VZIBMJ.DEF` に足して `VZIBMAX.DEF` などに) |

## ビルド

```powershell
86\VZ-Misc\bld\build.ps1 -Hard US
86\VZ-Misc\bld\build.ps1 -Hard IBMJ
86\VZ-Misc\bld\build.ps1 -Hard IBMAX
86\VZ-Misc\bld\build.ps1 -Hard TOOLS
```

`-Hard` は VZ の `mk.bat` の機種 (US、IBMJ、IBMAX など)。`TOOLS` は
`VMAP.COM` と `ZCOPY.COM`。できたものは `bin/` に入る。
MS-DOS 4.0 のソース (86/MS-DOS) の `v4.0/src/TOOLS` と DOSBox-X が要る
(`-Tools`、`-DosBox` で場所を替えられる)。


##
実装・作業は AI (主:Claude code、副:codex) まかせ。
