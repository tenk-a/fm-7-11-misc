# Run NitrOS-9 saverom in Fm11 and keep the disk image
param([int]$Wait = 120, [string]$Out = 'save2d.img')
$s = '\\wsl.localhost\Ubuntu-26.04\home\tenka\proj\flex\FM11\scripts\fm11.ps1'
Get-Process Fm11 -EA 0 | Stop-Process -Force; Start-Sleep 1
$img = "$env:TEMP\nsave.img"
Copy-Item '\\wsl.localhost\Ubuntu-26.04\home\tenka\proj\nitros9\recipes\fm11\floppy2d\l1_fm11.2d' $img -Force
& $s run -D2 $img | Out-Null
Start-Sleep $Wait
& $s type '2026/10/22 12:00:00\r'; Start-Sleep 8
& $s type 'saverom b boot_11.rom\r'; Start-Sleep 30
& $s type 'saverom s subsys11.rom\r'; Start-Sleep 120
& $s type 'dir -e\r'; Start-Sleep 10
& $s shot "$env:TEMP\nsave.png"
Get-Process Fm11 -EA 0 | Stop-Process -Force; Start-Sleep 3
Copy-Item $img "$env:TEMP\$Out" -Force
