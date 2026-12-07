# run_modes.ps1 -Modes 1P,2P,P2 -Dir lua/cpuai/dumps2/ [-Snap] [-Seconds 300]
param([string[]]$Modes = @("1P","2P","P2"), [string]$Dir = "lua/cpuai/dumps2/", [switch]$Snap, [int]$Seconds = 300, [string]$Script = "lua/cpuai/dumper.lua")
$root = Split-Path (Split-Path $PSScriptRoot)   # mame0289
New-Item -ItemType Directory -Force (Join-Path $root $Dir) | Out-Null
$jobs = foreach ($m in $Modes) {
  Start-Job -ArgumentList $m,$root,$Dir,$Snap.IsPresent,$Seconds,$Script -ScriptBlock {
    param($m,$root,$Dir,$snap,$sec,$script)
    Set-Location $root
    $env:TTT_MODE = $m; $env:TTT_NODEMO = "1"; $env:TTT_DIR = $Dir
    if ($snap) { $env:TTT_SNAP = "1" }
    & .\mame.exe tektagtuc1 -rompath roms -video none -sound none -nothrottle -skip_gameinfo `
      -snapshot_directory "lua/cpuai/snaps_$m" -snapname "%i" `
      -autoboot_script $script -seconds_to_run $sec *> "$Dir/stdout_$m.txt"
  }
}
$jobs | Wait-Job -Timeout 900 | Out-Null
$jobs | Remove-Job -Force
