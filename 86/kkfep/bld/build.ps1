# build.ps1: Windows build (nasm in PATH, tools\kkdic built first): bin\KKFEP.SYS .COM, KKFEP98, KKTEST.COM, KKFEP.TXT, *.DIC
param([string]$Nasm = 'nasm')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$kk = Join-Path $root '..\..\tools\kkdic\bin'
Set-Location (Join-Path $root 'src')
function Run {
    param([string]$Exe, [string[]]$A)
    & $Exe @A
    if ($LASTEXITCODE) { throw "$Exe $A : exit $LASTEXITCODE" }
}
$bin = Join-Path $root 'bin'
$bld = Join-Path $root 'build'
New-Item -ItemType Directory -Force $bin, $bld | Out-Null
if (-not (Test-Path "$kk\kkgen.exe")) { throw 'no tools\kkdic\bin\kkgen.exe (tools\kkdic\bld\build.bat)' }
cmd.exe /c "`"$kk\kkgen.exe`" > `"$bld\kktab.inc`""
if ($LASTEXITCODE) { throw 'kkgen failed' }
$i = @('-f', 'bin', '-I../build/')
Run $Nasm ($i + @('-o', '../bin/KKFEP.SYS', 'kkfep.asm'))
Run $Nasm ($i + @('-DCOM', '-o', '../bin/KKFEP.COM', 'kkfep.asm'))
Run $Nasm ($i + @('-DPC98', '-o', '../bin/KKFEP98.SYS', 'kkfep.asm'))
Run $Nasm ($i + @('-DPC98', '-DCOM', '-o', '../bin/KKFEP98.COM', 'kkfep.asm'))
Run $Nasm ($i + @('-o', '../bin/KKTEST.COM', 'kktest.asm'))
$l = [Text.Encoding]::GetEncoding(28591)
$t = $l.GetString([IO.File]::ReadAllBytes((Join-Path $root 'LICENSE'))) -replace "`r", '' -replace "`n", "`r`n"
[IO.File]::WriteAllBytes("$bin\KKFEP.TXT", $l.GetBytes($t))
foreach ($n in 'KKDIC.DIC', 'KKDIC.TXT', 'KKD128.DIC', 'KKD96.DIC', 'KKD64.DIC', 'KKD32.DIC', 'KKDMAX.DIC', 'KKDMAX.TXT') {
    if (Test-Path "$kk\$n") { Copy-Item "$kk\$n" "$bin\$n" -Force }
}
'kkfep: done'
