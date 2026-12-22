$ErrorActionPreference = 'Continue'
$tools = $PSScriptRoot
$log = Join-Path $tools 'codexhost-once-restart.log'
$env:Path = "D:\nodejs;D:\npm-global;D:\AntigravityCLI;D:\KimiCode\bin;" + $env:Path

function Write-Log([string]$msg) {
  try {
    Add-Content -LiteralPath $log -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg) -Encoding UTF8
  } catch {}
}

function Test-CodexHostHealthy {
  try {
    $out = & "D:\CodexHost\bin\codexhost.exe" status 2>&1 | Out-String
    return ($out -match 'Host:\s*running' -and $out -match 'Web:\s*running')
  } catch { return $false }
}

Write-Log '--- one-click open requested ---'

if (Test-CodexHostHealthy) {
  Write-Log 'CodexHost healthy; opening window only'
  try {
    Start-Process -FilePath "D:\CodexHost\bin\codexhost-start.exe" -WindowStyle Hidden
  } catch {
    Write-Log "open window failed: $($_.Exception.Message)"
  }
  exit 0
}

Write-Log 'CodexHost not healthy; cleaning stale processes/locks and starting'

try { & "D:\CodexHost\bin\codexhost.exe" stop 2>&1 | Out-Null } catch {}

# Stop only CodexHost-related processes (not other node apps / not this script).
$procs = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
  $_.ProcessId -ne $PID -and (
    $_.Name -match '^codexhost(-shell)?\.exe$' -or
    ($_.Name -eq 'node.exe' -and $_.CommandLine -match 'D:\\CodexHost|host-runtime\.mjs|console-server\.mjs|web-server\.mjs')
  )
}
foreach ($p in $procs) {
  Write-Log "stopping pid $($p.ProcessId) $($p.Name)"
  try { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue } catch {}
}
Start-Sleep -Seconds 2

# Remove dead-process lock and stale ready files.
try {
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $tools 'start-codexhost-clean.ps1') -NoStart
} catch {
  Write-Log "cleanup script failed: $($_.Exception.Message)"
}

# Safety fallback: if lock still exists after cleanup, keep alive lock only; otherwise remove.
$lock = "C:\Users\Administrator\.codexhost\mapping-store\store.lock"
if (Test-Path -LiteralPath $lock) {
  try {
    $j = Get-Content -LiteralPath $lock -Raw -Encoding UTF8 | ConvertFrom-Json
    $lp = [int]$j.pid
    if (-not (Get-Process -Id $lp -ErrorAction SilentlyContinue)) {
      Remove-Item -LiteralPath $lock -Force -ErrorAction SilentlyContinue
      Write-Log "fallback removed stale lock pid $lp"
    }
  } catch {
    Remove-Item -LiteralPath $lock -Force -ErrorAction SilentlyContinue
    Write-Log 'fallback removed unreadable lock'
  }
}

try {
  Start-Process -FilePath "D:\CodexHost\bin\codexhost-start.exe" -WindowStyle Hidden
  Write-Log 'CodexHost start requested'
} catch {
  Write-Log "start failed: $($_.Exception.Message)"
}

Start-Sleep -Seconds 18
$healthy = Test-CodexHostHealthy
Write-Log ("post-start healthy={0}" -f $healthy)
if ($healthy) {
  try {
    Get-Process -Name 'codexhost-shell' -ErrorAction SilentlyContinue | Out-Null
    Start-Process -FilePath "D:\CodexHost\bin\codexhost-start.exe" -WindowStyle Hidden
  } catch {}
}