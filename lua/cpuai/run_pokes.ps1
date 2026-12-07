# run_pokes.ps1 : run test_poke.lua in parallel, one MAME per candidate set.
# Usage: .\lua\cpuai\run_pokes.ps1 -Sets @{ A="243566=1"; B="243608=1" } [-When coin] [-Snap]
param([hashtable]$Sets, [string]$When = "fight", [switch]$Snap, [string]$Dir = "lua/cpuai/poke/")
$root = Split-Path (Split-Path $PSScriptRoot)
New-Item -ItemType Directory -Force (Join-Path $root $Dir) | Out-Null
$jobs = foreach ($k in $Sets.Keys) {
  Start-Job -ArgumentList $k,$Sets[$k],$root,$Dir,$When,$Snap.IsPresent -ScriptBlock {
    param($k,$poke,$root,$Dir,$when,$snap)
    Set-Location $root
    $env:TTT_LEN = "3600"; $env:TTT_MODE = $k; $env:TTT_POKE = $poke; $env:TTT_DIR = $Dir; $env:TTT_WHEN = $when
    if ($snap) { $env:TTT_SNAP = "1" }
    & .\mame.exe tektagtuc1 -rompath roms -video none -sound none -nothrottle -skip_gameinfo `
      -snapshot_directory "lua/cpuai/snaps_poke_$k" -snapname "%i" `
      -autoboot_script lua/cpuai/test_poke.lua -seconds_to_run 400 *> "$Dir/stdout_$k.txt"
  }
}
$jobs | Wait-Job -Timeout 1200 | Out-Null
$jobs | Remove-Job -Force
foreach ($k in $Sets.Keys) { Get-Content (Join-Path $root "$Dir/log_$k.txt") | Select-String "RESULT" | % { "$k : $($_.Line)" } }
