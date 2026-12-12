# build.ps1: Windows build (gcc in PATH): bin\mkkkdic.exe kkref.exe tkkref.exe kkgen.exe and the dictionaries bin\*.DIC
param([string]$Cc = 'gcc', [string]$Pubdic = '', [int]$DicMax = 300000)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
Set-Location (Join-Path $root 'src')
if (-not $Pubdic) { $Pubdic = Join-Path $root 'thirdparty\canna\dic\ideo\pubdic' }
function Run {
    param([string]$Exe, [string[]]$A)
    & $Exe @A
    if ($LASTEXITCODE) { throw "$Exe $A : exit $LASTEXITCODE" }
}
$bin = Join-Path $root 'bin'
$bld = Join-Path $root 'build'
New-Item -ItemType Directory -Force $bin, $bld | Out-Null
$cf = @('-std=c99', '-Wall', '-Wextra', '-O2', '-static')
Run $Cc ($cf + @('-o', "$bin\kkgen.exe", 'kkgen.c', 'tkk.c', 'kkeng.c', 'kktab.c', 'kkcode.c'))
Run $Cc ($cf + @('-DTKK', '-o', "$bin\tkkref.exe", 'kkref.c', 'tkk.c', 'kktab.c', 'kkcode.c'))
Run $Cc ($cf + @('-o', "$bin\mkkkdic.exe", 'mkkkdic.c', 'kktab.c', 'kkcode.c'))
Run $Cc ($cf + @('-o', "$bin\kkref.exe", 'kkref.c', 'kkeng.c', 'kktab.c', 'kkcode.c'))
if (-not (Test-Path (Join-Path $Pubdic 'COPYRIGHT'))) { 'kkdic: no pubdic, the dictionaries are not made'; exit 0 }

$euc = [Text.Encoding]::GetEncoding(20932)
$t = [IO.File]::ReadAllText((Join-Path $root 'dic\kkadd.txt'), (New-Object Text.UTF8Encoding $false)) -replace "`r", ''
[IO.File]::WriteAllBytes("$bld\kkadd.p", $euc.GetBytes($t))
$c = $euc.GetString([IO.File]::ReadAllBytes((Join-Path $Pubdic 'COPYRIGHT'))) -replace "`r", '' -replace "`n", "`r`n"
$txt = [Text.Encoding]::GetEncoding(932).GetBytes($c)
$in = @(Get-ChildItem (Join-Path $Pubdic '*.p') | Sort-Object Name | ForEach-Object FullName) + "$bld\kkadd.p"
foreach ($d in @(@('DIC', $DicMax), @('D128', 131072), @('D64', 65536), @('D32', 32768), @('DMAX', 0))) {
    $m = @()
    if ($d[1]) { $m = @('-m', "$($d[1])") }
    Run "$bin\mkkkdic.exe" ($m + @('-o', "$bin\KK$($d[0]).DIC") + $in)
    Run "$bin\mkkkdic.exe" (@('-t') + $m + @('-o', "$bin\TKK$($d[0]).DIC") + $in)
}
Run "$bin\mkkkdic.exe" (@('-m', '99328', '-o', "$bin\KKD96.DIC") + $in)
foreach ($n in 'KKDIC', 'KKDMAX', 'TKKDIC') { [IO.File]::WriteAllBytes("$bin\$n.TXT", $txt) }
'kkdic: done'
