# run_league.ps1 : run the CPU vs CPU league unattended (e.g. overnight)
#   - several MAME instances in parallel, each with its own seed, CSV and log (no write conflicts)
#   - an instance that exits or crashes is restarted until the time is up; results keep appending
#   - keeps Windows awake while running (no settings are changed; it stops when this script ends)
#   - at the end, all instance CSVs are merged into data\league_all.csv
#   - -Watch: one MAME in a window at normal speed with sound, to watch (or capture with OBS);
#     results go to data\results_watch.csv
#   - stop gracefully by creating lua\cpuai\data\STOP (the league manager does this); while running,
#     data\running_<mode>.json describes the run
#   - CPU difficulty is fixed by league.lua (TTT_LEVEL, default 8 = EX SUPER HARD); -Level keep uses the save's setting
# Usage (from anywhere):
#   powershell -ExecutionPolicy Bypass -File .\mame0289\lua\cpuai\run_league.ps1 -Instances 2 -Hours 8
#   powershell -ExecutionPolicy Bypass -File .\mame0289\lua\cpuai\run_league.ps1 -Watch -Hours 2
param(
  [int]$Instances = 2,
  [double]$Hours = 8,
  [int]$MatchesPerRun = 20,     # MAME restarts after this many matches (keeps long runs fresh)
  [string]$Save = "",           # unlocked nvram save to use (default: nvram\tektagt.nv if present)
  [switch]$Watch,               # one instance, window, normal speed, sound
  [string]$Level = "8"          # CPU difficulty 0-8 (8 = EX SUPER HARD) or "keep"
)
if ($Watch) { $Instances = 1 }
$started = Get-Date
$root = Split-Path (Split-Path $PSScriptRoot)          # ...\mame0289
Set-Location $root
$data = "lua/cpuai/data"
New-Item -ItemType Directory -Force $data | Out-Null
# MAME rewrites nvram when it exits, so every instance runs on its own copy of the save; the original is never touched.
if (-not $Save) { $Save = @("nvram\tektagt.nv") | Where-Object { Test-Path $_ } | Select-Object -First 1 }
if ($Save) { $Save = (Resolve-Path $Save).Path; Write-Host "Using save $Save (copied per instance)" } else { Write-Host "No save found: hidden characters stay locked, so TTT_HIDDEN=0" }

Add-Type -Namespace W -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
$deadline = (Get-Date).AddHours($Hours)
$mode = if ($Watch) { "watch" } else { "fast" }
$stop = "$data/STOP"
Remove-Item $stop, "$data/STOP_$mode" -ErrorAction SilentlyContinue
$state = "$data/running_$mode.json"
@{ mode = $mode; instances = $Instances; level = $Level; pid = $PID; started = (Get-Date -Format s); deadline = ($deadline | Get-Date -Format s) } |
  ConvertTo-Json | Set-Content $state -Encoding UTF8
Write-Host "League running until $deadline with $Instances instance(s)$(if ($Watch) {' (watch mode)'}), CPU level $Level. Results: lua\cpuai\data"

$isWatch = [bool]$Watch     # a plain variable: "[bool]$Watch" inside an argument list would be passed as text
$jobs = foreach ($n in 1..$Instances) {
  $i = if ($Watch) { "watch" } else { "i$n" }
  Start-Job -ArgumentList $i, $root, $data, $deadline, $MatchesPerRun, $Save, $isWatch, $Level -ScriptBlock {
    param($i, $root, $data, $deadline, $per, $save, $watch, $level)
    Set-Location $root
    $run = 0
    $myStop = if ($watch) { "$data/STOP_watch" } else { "$data/STOP_fast" }
    while ((Get-Date) -lt $deadline -and -not (Test-Path "$data/STOP") -and -not (Test-Path $myStop)) {
      $run++
      $env:TTT_SEED = [string](Get-Random -Maximum 2000000000)
      $env:TTT_CSV = "$data/results_$i.csv"
      $env:TTT_OUT = "$data/log_$i.txt"
      $env:TTT_MATCHES = "$per"
      $env:TTT_LEVEL = $level
      $nv = "$data/nvram_$i"
      New-Item -ItemType Directory -Force "$nv/tektagtuc1" | Out-Null
      if ($save) { Copy-Item $save "$nv/tektagtuc1/at28c16" -Force; $env:TTT_HIDDEN = "1" } else { $env:TTT_HIDDEN = "0" }
      $left = [int](($deadline - (Get-Date)).TotalSeconds)
      if ($left -lt 60) { break }
      # emulated seconds run at least as fast as real time, so this cap also bounds the real time
      $view = if ($watch) { "-window" } else { "-video none -sound none -nothrottle" }
      $mameArgs = "tektagtuc1 -rompath roms $view -skip_gameinfo -nvram_directory $nv -autoboot_script lua/cpuai/league.lua -seconds_to_run $left"
      $pr = Start-Process .\mame.exe -ArgumentList $mameArgs -PassThru -NoNewWindow `
        -RedirectStandardOutput "$data/stdout_$i.txt" -RedirectStandardError "$data/stderr_$i.txt"
      Set-Content "$data/mame_$i.pid" $pr.Id                  # lets the runner stop exactly the MAME it started
      $pr.WaitForExit(); $code = $pr.ExitCode
      Add-Content "$data/runner_$i.txt" ("{0} run {1} exited with code {2}" -f (Get-Date -Format s), $run, $code)
      if ($code -ne 0 -and $run -ge 3) { Start-Sleep -Seconds 30 }   # keeps failing (e.g. bad option): do not spin
    }
  }
}

try {
  while (($jobs | Where-Object State -eq 'Running').Count -gt 0) {
    [W.Power]::SetThreadExecutionState([Convert]::ToUInt32("80000001", 16)) | Out-Null   # ES_CONTINUOUS | ES_SYSTEM_REQUIRED
    $n = 0
    Get-ChildItem "$data/results_*.csv" -Exclude "*_old_*" -ErrorAction SilentlyContinue | ForEach-Object { $n += [Math]::Max((Get-Content $_).Count - 1, 0) }
    Write-Host ("{0}  matches recorded: {1}" -f (Get-Date -Format "HH:mm"), $n)
    for ($t = 0; $t -lt 30 -and ($jobs | Where-Object State -eq 'Running').Count -gt 0 -and -not (Test-Path $stop); $t++) { Start-Sleep -Seconds 10 }
    if (Test-Path $stop) { Write-Host "STOP requested"; break }   # report every 5 min, stop soon after the jobs end
  }
} finally {
  [W.Power]::SetThreadExecutionState([Convert]::ToUInt32("80000000", 16)) | Out-Null     # back to normal sleep behaviour
  Remove-Item $state -ErrorAction SilentlyContinue
  Set-Content "$data/STOP_$mode" ""        # tell this run's jobs not to start another MAME
  # stopping a job does not stop the MAME it started: end the ones this script launched
  foreach ($n in 1..$Instances) {
    $i = if ($Watch) { "watch" } else { "i$n" }
    $pidFile = "$data/mame_$i.pid"
    if (Test-Path $pidFile) {
      $mp = Get-Process -Id ([int](Get-Content $pidFile)) -ErrorAction SilentlyContinue
      if ($mp -and $mp.ProcessName -eq "mame" -and $mp.StartTime -ge $started) { $mp | Stop-Process -Force }
      Remove-Item $pidFile -ErrorAction SilentlyContinue
    }
  }
  # only now stop the jobs (a job waits for its MAME, so stopping it first would hang)
  $jobs | Stop-Job -ErrorAction SilentlyContinue; $jobs | Remove-Job -Force -ErrorAction SilentlyContinue
  Remove-Item "$data/STOP_$mode" -ErrorAction SilentlyContinue
  $rows = Get-ChildItem "$data/results_*.csv" -Exclude "*_old_*" -ErrorAction SilentlyContinue | ForEach-Object {
    $inst = $_.BaseName -replace 'results_', ''
    Import-Csv $_.FullName | Select-Object @{n='instance';e={$inst}}, *
  }
  if ($rows) { $rows | Export-Csv "$data/league_all.csv" -NoTypeInformation -Encoding UTF8; Write-Host "Merged $(@($rows).Count) matches into $data/league_all.csv" }
}

