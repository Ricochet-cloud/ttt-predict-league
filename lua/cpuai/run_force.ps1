# run_force.ps1 -Sets @{ h1 = @{ HOVER="35401C,35402A"; TESTS="0,1,2,3" } }
param([hashtable]$Sets, [int]$Seconds = 600)
$root = Split-Path (Split-Path $PSScriptRoot)
New-Item -ItemType Directory -Force (Join-Path $root "lua/cpuai/force") | Out-Null
$jobs = foreach ($k in $Sets.Keys) {
  $cfg = $Sets[$k]
  Start-Job -ArgumentList $k,$cfg.HOVER,$cfg.TESTS,$root,$Seconds -ScriptBlock {
    param($k,$hover,$tests,$root,$sec)
    Set-Location $root
    $env:TTT_MODE = $k; $env:TTT_TESTS = $tests
    if ($hover) { $env:TTT_HOVER = $hover }
    & .\mame.exe tektagtuc1 -rompath roms -video none -sound none -nothrottle -skip_gameinfo `
      -snapshot_directory "lua/cpuai/snaps_force_$k" -snapname "%i" `
      -autoboot_script lua/cpuai/force_test.lua -seconds_to_run $sec *> "lua/cpuai/force/stdout_$k.txt"
  }
}
$jobs | Wait-Job -Timeout 3000 | Out-Null
$jobs | Remove-Job -Force
foreach ($k in $Sets.Keys) { "== $k"; Get-Content (Join-Path $root "lua/cpuai/force/log_$k.txt") }
