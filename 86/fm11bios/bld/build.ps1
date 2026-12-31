# build.ps1: Windows build (nasm, g++, as63 in PATH): the shims bin\unified*, bin\dos, bin\boot, KEYT.COM FMC.COM, cmds\mkfm11dos.exe
#   -Experimental (or FM711MISC_EXPERIMENTAL=1): also the experimental shims bin\unified-512, bin\unified-256
param([string]$Nasm = 'nasm', [string]$Cxx = 'g++', [string]$As09 = 'as63', [int]$Cfg = 2, [int]$VramTop = 640, [switch]$Experimental)
$ErrorActionPreference = 'Stop'
if ($env:FM711MISC_EXPERIMENTAL -eq '1') { $Experimental = $true }
Set-Location (Split-Path $PSScriptRoot)
function Run {
    param([string]$Exe, [string[]]$A)
    & $Exe @A
    if ($LASTEXITCODE) { throw "$Exe $A : exit $LASTEXITCODE" }
}
function NewDir { param([string]$D) New-Item -ItemType Directory -Force $D | Out-Null }
function Gen09 {
    param([string]$Name, [string]$Label, [string]$Inc)
    Run $As09 @('-8', '-o=build/work/gen09.bin', "src/$Name.s09") | Out-Null
    $b = [IO.File]::ReadAllBytes((Join-Path $PWD 'build\work\gen09.bin'))
    $l = @("; generated from $Name.s09 (tools/gen09.sh, as63 -8): the sub CPU routine", "${Label}:")
    for ($i = 0; $i -lt $b.Length; $i += 12) {
        $e = [Math]::Min($i + 11, $b.Length - 1)
        $l += '        db ' + (($b[$i..$e] | ForEach-Object { '0x{0:x2}' -f $_ }) -join ', ')
    }
    $l += "${Label}len equ `$ - $Label"
    $t = ($l -join "`n") + "`n"
    $f = Join-Path $PWD "src\$Inc"
    if (-not (Test-Path $f) -or [IO.File]::ReadAllText($f) -cne $t) { [IO.File]::WriteAllText($f, $t, (New-Object Text.ASCIIEncoding)) }
}

NewDir build\work
Gen09 fmkj kj_eng fmkjeng.inc
Gen09 fmxt xt_eng fmxteng.inc
Gen09 fmstr str_eng fmstreng.inc
Gen09 fmgx gx_eng fmgxeng.inc
Run $Cxx @('-O2', '-Wall', '-static', '-o', 'build/work/gen_cp437.exe', 'tools/gen_cp437.cpp')
Run (Join-Path $PWD 'build\work\gen_cp437.exe') @('build/work/fmcp437.inc')
$t = [IO.File]::ReadAllText((Join-Path $PWD 'build\work\fmcp437.inc'))
$f = Join-Path $PWD 'src\fmcp437.inc'
if (-not (Test-Path $f) -or [IO.File]::ReadAllText($f) -cne $t) { [IO.File]::WriteAllText($f, $t, (New-Object Text.ASCIIEncoding)) }

$u = @('-f', 'bin', '-DUNIFIED', "-DDEFCFG=$Cfg", "-DVRAMTOP=$VramTop")
$shims = @(, @('unified', '-DSEC1024'))
if ($Experimental) { $shims += @(, @('unified-512', '-DSEC512')); $shims += @(, @('unified-256')) }
foreach ($s in $shims) {
    $n = $s[0]
    $f = $u
    if ($s.Count -gt 1) { $f = $u + $s[1] }
    NewDir "bin\$n"
    Run $Nasm ($f + @('-o', "bin/$n/fmboot.bin", 'src/fmboot.asm'))
    Run $Nasm ($f + @('-DBOOT2D', '-o', "bin/$n/fmboot2d.bin", 'src/fmboot.asm'))
    Run $Nasm ($f + @('-o', "bin/$n/fmboothd.bin", 'src/fmboothd.asm'))
    Run $Nasm ($f + @('-o', "bin/$n/fmbios.bin", 'src/fmbios.asm'))
}

NewDir bin\dos
$progs = @(@('FMDW.SYS', 'fmdwsys'), @('FMANSI.SYS', 'fmansi'), @('DWTIME.COM', 'dwtime'), @('FM11MODE.COM', 'fm11mode'),
           @('FMNLS.SYS', 'fmnls'), @('FMGX.COM', 'fmgx'), @('FMHD.SYS', 'fmhdsys'), @('FMHDFMT.STB', 'fmhdfmt'))
foreach ($p in $progs) { Run $Nasm @('-f', 'bin', '-o', "bin/dos/$($p[0])", "src/$($p[1]).asm") }
NewDir bin\boot
Run $Nasm @('-f', 'bin', '-o', 'bin/boot/edrboot.bin', 'src/edrboot.asm')

NewDir bin\test
NewDir build\test
Run $Nasm @('-f', 'bin', '-I', 'build/test/', '-I', 'test/asm/', '-o', 'bin/test/KEYT.COM', 'test/asm/keyt.asm')
$t = [IO.File]::ReadAllText((Join-Path $PWD 'test\asm\fmc.asm'), (New-Object Text.UTF8Encoding $false))
[IO.File]::WriteAllBytes((Join-Path $PWD 'build\test\fmc.sjis.asm'), [Text.Encoding]::GetEncoding(932).GetBytes($t))
Run $Nasm @('-f', 'bin', '-o', 'bin/test/FMC.COM', 'build/test/fmc.sjis.asm')

NewDir cmds
Run $Cxx @('-O2', '-std=c++17', '-Wall', '-static', '-o', 'cmds/mkfm11dos.exe', 'tools/mkfm11dos.cpp')
'fm11bios: done'
