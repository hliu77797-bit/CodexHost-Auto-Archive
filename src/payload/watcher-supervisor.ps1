$ErrorActionPreference = 'SilentlyContinue'
$tools = 'D:\CodexHost\tools'
$pidFile = Join-Path $tools 'watcher-supervisor.pid'
$log = Join-Path $tools 'watcher-supervisor.log'

function Write-SupLog([string]$msg) {
  try { Add-Content -LiteralPath $log -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg) -Encoding UTF8 } catch {}
}

# Single instance: only exit if another supervisor process is alive.
if (Test-Path -LiteralPath $pidFile) {
  try {
    $oldPid = [int](Get-Content -LiteralPath $pidFile -Raw)
    if ($oldPid -ne $PID) {
      $oldProc = Get-CimInstance Win32_Process -Filter "ProcessId=$oldPid" -ErrorAction SilentlyContinue
      if ($oldProc -and $oldProc.Name -eq 'powershell.exe' -and $oldProc.CommandLine -match 'watcher-supervisor') { exit }
    }
  } catch {}
}
Set-Content -LiteralPath $pidFile -Value $PID -Encoding ASCII
Write-SupLog "supervisor started pid=$PID"

function Get-WatcherProc {
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match 'image-sync-watcher\.ps1' -and $_.ProcessId -ne $PID } |
    Select-Object -First 1
}

$lastStart = [DateTime]::MinValue
while ($true) {
  $w = Get-WatcherProc
  if (-not $w) {
    if (((Get-Date) - $lastStart).TotalSeconds -gt 30) {
      try {
        Start-Process -FilePath 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' `
          -ArgumentList '-NoProfile','-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',(Join-Path $tools 'image-sync-watcher.ps1') `
          -WindowStyle Hidden
        $lastStart = Get-Date
        Write-SupLog "watcher missing; started it"
      } catch {
        Write-SupLog "failed to start watcher: $($_.Exception.Message)"
      }
    }
  }
  Start-Sleep -Seconds 15
}