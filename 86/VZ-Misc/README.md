# VZ-Misc

FM-11 の MS-DOS / EDR-DOS のディスクに入れる VZ Editor 1.6 を作る。
[VZ Editor のソース](https://github.com/vcraftjp/VZEditor)
(`86/VZEditor`) をそのままビルドし、FM-11 用の定義 `src/AXFM.DEF` を足す。

実装・作業は AI (主:Claude code、副:codex) まかせ。

## ビルド

```powershell
86\VZ-Misc\bld\build.ps1 -Hard US
86\VZ-Misc\bld\build.ps1 -Hard IBMJ
86\VZ-Misc\bld\build.ps1 -Hard IBMAX
86\VZ-Misc\bld\build.ps1 -Hard TOOLS
```

`-Hard` は VZ の `mk.bat` の機種。`TOOLS` は `VMAP.COM` と `ZCOPY.COM`。
できたものは `bin/` に入る。

DOSBox-X と、MS-DOS 4.0 のソース (`86/MS-DOS`) の `v4.0/src/TOOLS` が要る。
場所は `-DosBox` と `-Tools` で替えられる。
