param(
    [string]$Img = (Join-Path $PSScriptRoot '..\build\kkfep.2hd'),
    [string]$Name = 'kk',
    [string[]]$Steps = @('2026-12-05\r', '\r', 'shot'),
    [string]$ImgD = '',
    [int]$Wait = 45,
    [int]$Step = 5
)
# Boot an image in Fm11.exe (MS-DOS FM-11 port scripts) and run steps: text (WM_CHAR, '\r' = Enter), 'vk:79,20' (keys), 'wait:N', 'shot'.
# Screenshots: ..\build\shot\<Name>-<n>.png
$M = Join-Path $PSScriptRoot '..\..\MS-DOS\v4.0-FM11'
$fm = Join-Path $M 'cmds\fm11.ps1'
$out = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')).Path 'build\shot'
New-Item -ItemType Directory -Force $out | Out-Null
$img = (Resolve-Path $Img).Path
if ($ImgD) { $ImgD = (Resolve-Path $ImgD).Path }
& (Join-Path $M 'cmds\run.ps1') -Img $img -ImgD $ImgD -Name "$Name-boot" -Wait $Wait -Keep 2>&1 | Out-Null
$n = 0
foreach ($s in $Steps) {
    if ($s -eq 'shot') {
        $n++
        & $fm shot (Join-Path $out "$Name-$n.png") 2>&1 | Select-Object -Last 1
    } elseif ($s.StartsWith('wait:')) {
        Start-Sleep ([int]$s.Substring(5))
    } elseif ($s.StartsWith('vk:')) {
        $v = $s.Substring(3).Split(',') | ForEach-Object { [Convert]::ToInt32($_, 16) }
        & (Join-Path $M 'test\fm11key.ps1') -Vk $v
        Start-Sleep $Step
    } else {
        & $fm type $s 2>&1 | Out-Null
        Start-Sleep $Step
    }
}
Get-Process Fm11 -EA 0 | Where-Object { $_.Path -like '*\dos-fm11\*' } | Stop-Process -Force
