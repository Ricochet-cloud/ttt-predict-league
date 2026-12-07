# run_sel.ps1 -Seeds 2,3,4 : run select_probe.lua in parallel with different seeds
param([int[]]$Seeds = @(2,3,4))
$root = Split-Path (Split-Path $PSScriptRoot)
$jobs = foreach ($s in $Seeds) {
  Start-Job -ArgumentList $s,$root -ScriptBlock {
    param($s,$root)
    Set-Location $root
    $env:TTT_MODE = "s$s"; $env:TTT_SEED = "$s"
    & .\mame.exe tektagtuc1 -rompath roms -video none -sound none -nothrottle -skip_gameinfo `
      -snapshot_directory "lua/cpuai/snaps_sel_s$s" -snapname "%i" `
      -autoboot_script lua/cpuai/select_probe.lua -seconds_to_run 200 *> "lua/cpuai/sel/stdout_s$s.txt"
  }
}
$jobs | Wait-Job -Timeout 1200 | Out-Null
$jobs | Remove-Job -Force
foreach ($s in $Seeds) { "s$s : " + ((Get-Content (Join-Path $root "lua/cpuai/sel/log_s$s.txt")) -join " | ") }
