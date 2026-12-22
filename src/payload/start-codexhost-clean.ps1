param(
  [string]$DataDir = "C:\Users\Administrator\.codexhost",
  [switch]$NoStart,
  [switch]$DryRun
)
$ErrorActionPreference = 'Continue'
$log = Join-Path $PSScriptRoot 'codexhost-clean-start.log'

function Write-Log([string]$msg) {
  try {
    Add-Content -LiteralPath $log -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg) -Encoding UTF8
  } catch {}
}

$lock = Join-Path $DataDir "mapping-store\store.lock"
if (Test-Path -LiteralPath $lock) {
  $stale = $false
  try {
    $j = Get-Content -LiteralPath $lock -Raw -Encoding UTF8 | ConvertFrom-Json
    $lockPid = [int]$j.pid
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId=$lockPid" -ErrorAction SilentlyContinue
    if (-not $proc) {
      $stale = $true
      Write-Log "stale lock: pid $lockPid is not running"
    }
    elseif ($proc.Name -notmatch '^node\.exe$' -or $proc.CommandLine -notmatch 'host-runtime\.mjs') {
      $stale = $true
      Write-Log "stale lock: pid $lockPid reused by $($proc.Name)"
    }
    else {
      Write-Log "lock alive: pid $lockPid ($($proc.Name))"
    }
  }
  catch {
    $stale = $true
    Write-Log "stale lock: unreadable ($($_.Exception.Message))"
  }

  if ($stale -and -not $DryRun) {
    Remove-Item -LiteralPath $lock -Force -ErrorAction SilentlyContinue
    Write-Log "removed stale lock: $lock"
    foreach ($rf in @("shared-host-ready.json", "web-service-ready.json", "web-service-node-ready.json")) {
      $p = Join-Path $DataDir $rf
      if (Test-Path -LiteralPath $p) {
        try {
          $rj = Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json
          $rp = [int]$rj.pid
          $rproc = Get-CimInstance Win32_Process -Filter "ProcessId=$rp" -ErrorAction SilentlyContinue
          if (-not $rproc -or $rproc.Name -notmatch 'node\.exe|codexhost\.exe') {
            Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
            Write-Log "removed stale ready file: $rf (pid $rp)"
          }
        }
        catch {
          Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
          Write-Log "removed unreadable ready file: $rf"
        }
      }
    }
  }
}
else {
  Write-Log "no lock file; starting normally"
}

if ($NoStart) { exit 0 }

try {
  $running = Get-CimInstance Win32_Process -Filter "Name='codexhost.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match 'launch' }
  if ($running) {
    Write-Log "CodexHost already launching/running; skip start"
  }
  else {
    Write-Log "starting CodexHost"
    Start-Process -FilePath "D:\CodexHost\bin\codexhost-start.exe" -ArgumentList "--autostart" -WindowStyle Hidden
  }
}
catch {
  Write-Log "start failed: $($_.Exception.Message)"
}