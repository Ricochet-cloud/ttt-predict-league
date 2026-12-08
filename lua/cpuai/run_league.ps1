# run_league.ps1 : run the CPU vs CPU league unattended (e.g. overnight)
#   - several MAME instances in parallel, each with its own seed, CSV and log (no write conflicts)
#   - an instance that exits or crashes is restarted until the time is up; results keep appending
#   - keeps Windows awake while running (no settings are changed; it stops when this script ends)
#   - at the end, all instance CSVs are merged into data\league_all.csv
# Usage (from anywhere):
#   powershell -ExecutionPolicy Bypass -File .\mame0289\lua\cpuai\run_league.ps1 -Instances 2 -Hours 8
param(
  [int]$Instances = 2,
  [double]$Hours = 8,
  [int]$MatchesPerRun = 20,     # MAME restarts after this many matches (keeps long runs fresh)
  [string]$Save = ""            # unlocked nvram save to use (default: nvram\tektagt.nv if present)
)
$root = Split-Path (Split-Path $PSScriptRoot)          # ...\mame0289
Set-Location $root
$data = "lua/cpuai/data"
New-Item -ItemType Directory -Force $data | Out-Null
# MAME rewrites nvram when it exits, so every instance runs on its own copy of the save; the original is never touched.
if (-not $Save) { $Save = @("nvram\tektagt.nv") | Where-Object { Test-Path $_ } | Select-Object -First 1 }
if ($Save) { $Save = (Resolve-Path $Save).Path; Write-Host "Using save $Save (copied per instance)" } else { Write-Host "No save found: hidden characters stay locked, so TTT_HIDDEN=0" }

Add-Type -Namespace W -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
$deadline = (Get-Date).AddHours($Hours)
Write-Host "League running until $deadline with $Instances instance(s). Results: lua\cpuai\data"

$jobs = foreach ($i in 1..$Instances) {
  Start-Job -ArgumentList $i, $root, $data, $deadline, $MatchesPerRun, $Save -ScriptBlock {
    param($i, $root, $data, $deadline, $per, $save)
    Set-Location $root
    $run = 0
    while ((Get-Date) -lt $deadline) {
      $run++
      $env:TTT_SEED = [string](Get-Random -Maximum 2000000000)
      $env:TTT_CSV = "$data/results_i$i.csv"
      $env:TTT_OUT = "$data/log_i$i.txt"
      $env:TTT_MATCHES = "$per"
      $nv = "$data/nvram_i$i"
      New-Item -ItemType Directory -Force "$nv/tektagtuc1" | Out-Null
      if ($save) { Copy-Item $save "$nv/tektagtuc1/at28c16" -Force; $env:TTT_HIDDEN = "1" } else { $env:TTT_HIDDEN = "0" }
      $left = [int](($deadline - (Get-Date)).TotalSeconds)
      if ($left -lt 60) { break }
      # emulated seconds run a bit faster than real time, so this cap also bounds the real time
      & .\mame.exe tektagtuc1 -rompath roms -video none -sound none -nothrottle -skip_gameinfo `
        -nvram_directory $nv -autoboot_script lua/cpuai/league.lua -seconds_to_run $left *> "$data/stdout_i$i.txt"
      Add-Content "$data/runner_i$i.txt" ("{0} run {1} exited with code {2}" -f (Get-Date -Format s), $run, $LASTEXITCODE)
    }
  }
}

try {
  while (($jobs | Where-Object State -eq 'Running').Count -gt 0) {
    [W.Power]::SetThreadExecutionState([Convert]::ToUInt32("80000001", 16)) | Out-Null   # ES_CONTINUOUS | ES_SYSTEM_REQUIRED
    $n = 0
    Get-ChildItem "$data/results_i*.csv" -ErrorAction SilentlyContinue | ForEach-Object { $n += [Math]::Max((Get-Content $_).Count - 1, 0) }
    Write-Host ("{0}  matches recorded: {1}" -f (Get-Date -Format "HH:mm"), $n)
    for ($t = 0; $t -lt 30 -and ($jobs | Where-Object State -eq 'Running').Count -gt 0; $t++) { Start-Sleep -Seconds 10 }   # report every 5 min, stop soon after the jobs end
  }
} finally {
  [W.Power]::SetThreadExecutionState([Convert]::ToUInt32("80000000", 16)) | Out-Null     # back to normal sleep behaviour
  $jobs | Stop-Job -ErrorAction SilentlyContinue; $jobs | Remove-Job -Force -ErrorAction SilentlyContinue
  $rows = Get-ChildItem "$data/results_i*.csv" -ErrorAction SilentlyContinue | ForEach-Object {
    $inst = $_.BaseName -replace 'results_', ''
    Import-Csv $_.FullName | Select-Object @{n='instance';e={$inst}}, *
  }
  if ($rows) { $rows | Export-Csv "$data/league_all.csv" -NoTypeInformation -Encoding UTF8; Write-Host "Merged $(@($rows).Count) matches into $data/league_all.csv" }
}

