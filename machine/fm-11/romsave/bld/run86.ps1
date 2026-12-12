# Boot a 2HD image in Fm11 in 8086 mode and take a screenshot
param([string]$Img, [string]$Out = 'p86.png', [int]$Wait = 40, [int]$ModeSw = 247)
$s = '\\wsl.localhost\Ubuntu-26.04\home\tenka\proj\flex\FM11\scripts\fm11.ps1'
Get-Process Fm11 -EA 0 | Stop-Process -Force; Start-Sleep 1
$ext = [IO.Path]::GetExtension($Img); $dst = "$env:TEMP\p86$ext"; Copy-Item $Img $dst -Force
$k = 'HKCU:\Software\Culti\Fm11\FM11'
if (-not (Test-Path $k)) { New-Item -Path $k | Out-Null }
Set-ItemProperty $k -Name 'ModeSW' -Value $ModeSw -Type DWord
& $s run -H2 $dst | Out-Null
Start-Sleep $Wait
& $s shot "$env:TEMP\$Out"
