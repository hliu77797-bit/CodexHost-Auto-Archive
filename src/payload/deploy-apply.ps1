param(
  [string]$CodexHostDir = "D:\CodexHost",
  [string]$WorkspaceDir = "D:\Codex工作区",
  [string]$GroupName = "导演工作室",
  [string]$ReviewTime = "23:30",
  [string]$ConfigFile = "",
  [string]$AppExe = ""
)
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$toolsDir = Join-Path $CodexHostDir 'tools'
$logFile = Join-Path $toolsDir 'deploy.log'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# 读取行业归档配置（由软件写入 tools\archive-config.json）
$cfgPath = if ($ConfigFile) { $ConfigFile } else { Join-Path $toolsDir 'archive-config.json' }
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if ($cfg) {
  if ($cfg.workspace) { $WorkspaceDir = [string]$cfg.workspace }
  if ($cfg.group) { $GroupName = [string]$cfg.group }
  if ($cfg.reviewTime) { $ReviewTime = [string]$cfg.reviewTime }
}
$allFolders = @()
if ($cfg -and $cfg.allFolders) { $allFolders = @($cfg.allFolders | ForEach-Object { [string]$_ } | Where-Object { $_ }) }
if ($allFolders.Count -eq 0) { $allFolders = @('图片','分镜','剧本','聊天记录','视频','音频','文档','其他','沉淀') }
$presetName = if ($cfg -and $cfg.preset) { [string]$cfg.preset } else { '自定义' }

function Write-DeployLog([string]$msg) {
  $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
  try { [IO.File]::AppendAllText($logFile, $line + "`r`n", $utf8NoBom) } catch {}
  Write-Output $line
}
function Step-Done([string]$msg) { Write-DeployLog "OK|$msg" }
function Step-Warn([string]$msg) { Write-DeployLog "WARN|$msg" }
function Step-Fail([string]$msg) { Write-DeployLog "ERR|$msg" }

Write-DeployLog "START deploy CodexHostDir=$CodexHostDir WorkspaceDir=$WorkspaceDir Group=$GroupName Time=$ReviewTime Preset=$presetName"

# 0) Admin check
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Step-Fail "需要管理员权限"; exit 2 }
Step-Done "管理员权限 OK"

# 1) Directories & workspace skeleton
try {
  if (-not (Test-Path -LiteralPath $toolsDir)) { [IO.Directory]::CreateDirectory($toolsDir) | Out-Null }
  if (-not (Test-Path -LiteralPath $WorkspaceDir)) { [IO.Directory]::CreateDirectory($WorkspaceDir) | Out-Null }
  $dayName = "{0}年{1}月{2}日" -f (Get-Date).Year, (Get-Date).Month, (Get-Date).Day
  $dayDir = Join-Path $WorkspaceDir $dayName
  foreach ($sub in $allFolders) {
    $p = Join-Path $dayDir $sub
    if (-not (Test-Path -LiteralPath $p)) { [IO.Directory]::CreateDirectory($p) | Out-Null }
  }
  Step-Done "工作区目录结构 OK（$($allFolders.Count) 个分类）：$dayDir"
} catch { Step-Fail "创建工作区目录失败: $($_.Exception.Message)" }

# 2) Initialize review-state only if missing
try {
  $statePath = Join-Path $toolsDir 'review-state.json'
  if (-not (Test-Path -LiteralPath $statePath)) {
    $y = (Get-Date).Date.AddDays(-1)
    $st = [ordered]@{
      lastReviewedDate = $y.ToString('yyyy-MM-dd')
      lastCutoffAt = (Get-Date).Date.ToString('yyyy-MM-ddTHH:mm:ssK')
      lastAttemptAt = ""
    }
    [IO.File]::WriteAllText($statePath, ($st | ConvertTo-Json -Depth 4), $utf8NoBom)
    Step-Done "已初始化 review-state.json"
  } else { Step-Done "review-state.json 已存在，保留" }
} catch { Step-Warn "初始化 review-state.json 失败: $($_.Exception.Message)" }

# 3) Scheduled tasks
$chExe = Join-Path $CodexHostDir 'bin\codexhost.exe'
$startExe = Join-Path $CodexHostDir 'bin\codexhost-start.exe'
$wakeScript = Join-Path $toolsDir 'wake-review.ps1'
$lockScript = Join-Path $toolsDir 'start-codexhost-clean.ps1'

try {
  $now = Get-Date
  $parts = $ReviewTime -split ':'
  $hh = [int]$parts[0]; $mm = [int]$parts[1]
  $at = $now.Date.AddHours($hh).AddMinutes($mm)
  if ($at -lt $now) { $at = $at.AddDays(1) }
  $userName = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
  $actionReview = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $wakeScript)
  $triggerReview = New-ScheduledTaskTrigger -Daily -At $at
  $principalReview = New-ScheduledTaskPrincipal -UserId $userName -LogonType Interactive -RunLevel Highest
  $settingsReview = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -WakeToRun -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 2)
  Register-ScheduledTask -TaskName 'CodexHost每日沉淀' -Action $actionReview -Trigger $triggerReview -Principal $principalReview -Settings $settingsReview -Force | Out-Null
  Step-Done "计划任务「CodexHost每日沉淀」已注册：每天 $ReviewTime，WakeToRun 开启"
} catch { Step-Fail "注册每日沉淀任务失败: $($_.Exception.Message)" }

try {
  $actionLock = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}" -NoStart' -f $lockScript)
  $triggerLock = New-ScheduledTaskTrigger -AtStartup
  $principalLock = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
  $settingsLock = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
  Register-ScheduledTask -TaskName 'CodexHost开机清锁' -Action $actionLock -Trigger $triggerLock -Principal $principalLock -Settings $settingsLock -Force | Out-Null
  Step-Done "计划任务「CodexHost开机清锁」已注册：系统启动时自动清理过期锁"
} catch { Step-Fail "注册开机清锁任务失败: $($_.Exception.Message)" }

# 4) Power settings: hibernate + wake timers
try {
  & powercfg.exe /hibernate on 2>&1 | Out-Null
  & powercfg.exe /setacvalueindex SCHEME_CURRENT 238C9FA8-0AAD-41ED-83F4-97BE242C8F20 BD3B718A-0680-4D9D-8AB2-E1D2B4AC806D 1 2>&1 | Out-Null
  & powercfg.exe /setdcvalueindex SCHEME_CURRENT 238C9FA8-0AAD-41ED-83F4-97BE242C8F20 BD3B718A-0680-4D9D-8AB2-E1D2B4AC806D 1 2>&1 | Out-Null
  & powercfg.exe /setactive SCHEME_CURRENT 2>&1 | Out-Null
  $pwr = (& powercfg.exe /a 2>&1 | Out-String)
  if ($pwr -match '休眠' -and $pwr -notmatch '休眠\s*不可用') { Step-Done "休眠已启用、RTC 唤醒定时器已允许" }
  else { Step-Warn "powercfg 已执行，但未能确认休眠状态，请查看 powercfg /a" }
} catch { Step-Warn "电源配置失败: $($_.Exception.Message)" }

# 5) AutoAdminLogon
try {
  $wl = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
  Set-ItemProperty -Path $wl -Name 'AutoAdminLogon' -Value '1' -Type String
  $curUser = $env:USERNAME
  if (-not (Get-ItemProperty -Path $wl -Name 'DefaultUserName' -ErrorAction SilentlyContinue)) {
    Set-ItemProperty -Path $wl -Name 'DefaultUserName' -Value $curUser -Type String
  }
  Step-Done "自动登录已启用（AutoAdminLogon=1，用户 $curUser）"
} catch { Step-Warn "设置自动登录失败: $($_.Exception.Message)" }

# 6) HKCU Run: CodexHost autostart (startup lock-clean task runs before logon)
try {
  $runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
  if (-not (Test-Path $runKey)) { New-Item -Path $runKey -Force | Out-Null }
  $runVal = '"' + $startExe + '" --autostart'
  Set-ItemProperty -Path $runKey -Name 'codexhost' -Value $runVal -Type String
  Step-Done "开机自启已设置：$runVal"
} catch { Step-Warn "写入开机自启失败: $($_.Exception.Message)" }

# 7) Shortcuts
try {
  $sh = New-Object -ComObject WScript.Shell
  $startupDir = [Environment]::GetFolderPath('Startup')
  $supLnk = Join-Path $startupDir 'CodexHost图片自动归档.lnk'
  $supSc = $sh.CreateShortcut($supLnk)
  $supSc.TargetPath = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'
  $supSc.Arguments = ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f (Join-Path $toolsDir 'watcher-supervisor.ps1'))
  $supSc.WorkingDirectory = $toolsDir
  $supSc.Save()
  Step-Done "开机启动快捷方式 OK：$supLnk"

  $desktopDir = [Environment]::GetFolderPath('Desktop')
  $onceLnk = Join-Path $desktopDir '一键重开CodexHost.lnk'
  $onceSc = $sh.CreateShortcut($onceLnk)
  $onceSc.TargetPath = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'
  $onceSc.Arguments = ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f (Join-Path $toolsDir 'restart-codexhost-once.ps1'))
  $onceSc.WorkingDirectory = $toolsDir
  $shellIcon = Join-Path $CodexHostDir 'libexec\codexhost-shell.exe'
  if (Test-Path -LiteralPath $shellIcon) { $onceSc.IconLocation = "$shellIcon,0" }
  $onceSc.Description = '一键重开 CodexHost（自动清理残留锁）'
  $onceSc.Save()
  Step-Done "桌面快捷方式 OK：$onceLnk"

  if ($AppExe -and (Test-Path -LiteralPath $AppExe)) {
    $appLnk = Join-Path $desktopDir 'CodexHost自动归档助手.lnk'
    $appSc = $sh.CreateShortcut($appLnk)
    $appSc.TargetPath = $AppExe
    $appSc.WorkingDirectory = Split-Path $AppExe -Parent
    $appSc.Description = 'CodexHost自动归档助手（一键部署/检测）'
    $appSc.Save()
    Step-Done "桌面快捷方式 OK：$appLnk"
  }
} catch { Step-Warn "创建快捷方式失败: $($_.Exception.Message)" }

# 8) Restart watcher + supervisor so new scripts take effect
try {
  $procs = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object {
    $_.ProcessId -ne $PID -and $_.CommandLine -match 'watcher-supervisor\.ps1|image-sync-watcher\.ps1'
  }
  foreach ($p in $procs) { try { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue } catch {} }
  Start-Sleep -Seconds 2
  Start-Process -FilePath 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' `
    -ArgumentList '-NoProfile','-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',(Join-Path $toolsDir 'watcher-supervisor.ps1') -WindowStyle Hidden
  Start-Sleep -Seconds 3
  $w = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'image-sync-watcher\.ps1' }
  if ($w) { Step-Done "后台守护已启动（watcher PID $($w[0].ProcessId)）" } else { Step-Warn "已尝试启动守护，但暂未检测到 watcher 进程" }
} catch { Step-Warn "重启守护进程失败: $($_.Exception.Message)" }

# 9) Ensure CodexHost healthy is optional; do not force restart if running
try {
  $st = (& $chExe status 2>&1 | Out-String)
  if ($st -match 'Host:\s*running') { Step-Done "CodexHost 当前运行正常" }
  else { Step-Warn "CodexHost 当前未在运行，稍后双击「一键重开CodexHost」或重启电脑即可自动启动" }
} catch { Step-Warn "读取 CodexHost 状态失败: $($_.Exception.Message)" }

Write-DeployLog "DONE deploy"
exit 0