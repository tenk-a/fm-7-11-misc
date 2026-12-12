# Build VZ Editor 1.6 from ..\..\VZEditor\SRC with the MS-DOS 4.0 MASM, LINK, EXE2BIN in DOSBox-X.
# Work: VZ-Misc\build\<hard>, output: VZ-Misc\bin\VZ<hard>.COM (TOOLS: VMAP.COM ZCOPY.COM).
param(
    [string]$Hard = 'US',
    [string]$Src = '',
    [string]$DosBox = 'C:\emu\DOSBox-X\dosbox-x.exe',
    [string]$Tools = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\MS-DOS\v4.0\src\TOOLS')),
    [int]$TimeoutSec = 600
)
$misc = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Src) { $Src = [IO.Path]::GetFullPath((Join-Path $misc '..\VZEditor\SRC')) }
$work = Join-Path $misc "build\$Hard"
$bin = Join-Path $misc 'bin'
Remove-Item $work -Recurse -Force -EA 0
New-Item -ItemType Directory -Force $work | Out-Null
Copy-Item (Join-Path $Src '*') $work -Recurse -Force
foreach ($t in 'MASM.EXE', 'LINK.EXE', 'EXE2BIN.EXE') { Copy-Item (Join-Path $Tools $t) $work -Force }
$lines = @('@echo off', "set HARD=$Hard", 'del build.log >nul')
if ($Hard -eq 'TOOLS') {
    $outs = @('VMAP', 'ZCOPY')
    foreach ($m in $outs) {
        $lines += "echo === $m >> build.log"
        $lines += "masm /ml $m; >> build.log"
        $lines += "link /m /noi $m,$m,$m; >> build.log"
        $lines += "exe2bin $m.exe $m.com >> build.log"
    }
} else {
    $outs = @("vz$Hard")
    $mods = (Get-Content (Join-Path $work 'VZ.LNK') | ForEach-Object { $_.Replace([string][char]0x1A, '').Trim().TrimEnd('+') } | Where-Object { $_ })
    foreach ($m in $mods) {
        $lines += "echo === $m >> build.log"
        $lines += "masm /ml /d$Hard $m; >> build.log"
    }
    $lines += 'echo === link >> build.log'
    $rsp = @(); for ($i = 0; $i -lt $mods.Count; $i++) { $rsp += $mods[$i] + $(if ($i -lt $mods.Count - 1) { '+' } else { ",vz$Hard,vz$Hard;" }) }
    Set-Content (Join-Path $work 'VZL.RSP') $rsp -Encoding ascii
    $lines += "link /m /noi @vzl.rsp >> build.log"
    $lines += "exe2bin vz$Hard.exe vz$Hard.com >> build.log"
}
$lines += 'echo done > done.flg'
Set-Content (Join-Path $work 'B.BAT') $lines -Encoding ascii
$conf = Join-Path $work 'dosbox.conf'
@"
[sdl]
fullscreen=false
output=surface
[dosbox]
title=vz-build
[cpu]
core=normal
cputype=486
cycles=max
[autoexec]
@echo off
mount c $work
c:
call b.bat
exit
"@ | Set-Content -Path $conf -Encoding ascii
$p = Start-Process $DosBox -ArgumentList '-conf', $conf, '-fastlaunch', '-nopromptfolder' -PassThru -WindowStyle Minimized
if (-not $p.WaitForExit($TimeoutSec * 1000)) { $p.Kill(); Write-Warning 'timed out' }
$log = Join-Path $work 'build.log'
if (Test-Path $log) { Get-Content $log | Select-String -Pattern 'rror|warning|fatal|unresolved|not found' | Select-Object -First 25 }
New-Item -ItemType Directory -Force $bin | Out-Null
foreach ($o in $outs) {
    $com = Join-Path $work "$o.com"
    $dst = Join-Path $bin ($o.ToUpper() + '.COM')
    Remove-Item $dst -Force -EA 0
    if (Test-Path $com) { Copy-Item $com $dst; Get-Item $dst | Select-Object Name, Length } else { Write-Warning "no $o.com" }
}
