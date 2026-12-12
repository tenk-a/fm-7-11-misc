# Run FLEX SAVEROM in Fm11 and take a screenshot
param([int]$Wait = 150)
$s = '\\wsl.localhost\Ubuntu-26.04\home\tenka\proj\flex\FM11\scripts\fm11.ps1'
Get-Process Fm11 -EA 0 | Stop-Process -Force; Start-Sleep 1
$img = "$env:TEMP\fsave.img"
Copy-Item (Join-Path $PSScriptRoot '..\bin\flex-fm11-saverom.2d') $img -Force
& $s run -D2 $img | Out-Null
Start-Sleep $Wait
& $s type '10,22,26\r'; Start-Sleep 4
& $s type 'SAVEROM B BOOT_11.ROM\r'; Start-Sleep 20
& $s type 'SAVEROM S SUBSYS11.ROM\r'; Start-Sleep 60
& $s type 'CAT\r'; Start-Sleep 10
& $s shot "$env:TEMP\save1.png"
Get-Process Fm11 -EA 0 | Stop-Process -Force
$o = Join-Path $PSScriptRoot '..\build'; New-Item -ItemType Directory -Force $o | Out-Null
Copy-Item $img (Join-Path $o 'fsave-after.2d') -Force
