param(
  [string]$CodexHostDir = "D:\CodexHost",
  [string]$WorkspaceDir = "D:\Codex工作区",
  [string]$GroupName = "导演工作室",
  [string]$ReviewTime = "23:30"
)
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$toolsDir = Join-Path $CodexHostDir 'tools'
$cfg = $null
$cfgPath = Join-Path $toolsDir 'archive-config.json'
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
$presetName = if ($cfg -and $cfg.preset) { [string]$cfg.preset } else { '自定义' }
$allFolders = @()
if ($cfg -and $cfg.allFolders) { $allFolders = @($cfg.allFolders | ForEach-Object { [string]$_ } | Where-Object { $_ }) }
function Out-Item([string]$key, [string]$status, [string]$detail) {
  Write-Output ("{0}|{1}|{2}" -f $key, $status, ($detail -replace '[\r\n|]+', ' '))
}

$chExe = Join-Path $CodexHostDir 'bin\codexhost.exe'
$startExe = Join-Path $CodexHostDir 'bin\codexhost-start.exe'

if ((Test-Path -LiteralPath $chExe) -and (Test-Path -LiteralPath $startExe)) {
  Out-Item 'codexhost_installed' 'ok' ("已找到 CodexHost：{0}" -f $CodexHostDir)
} else {
  Out-Item 'codexhost_installed' 'err' ("未找到 CodexHost 可执行文件：{0}" -f $CodexHostDir)
}

try {
  $st = (& $chExe status 2>&1 | Out-String)
  if ($st -match 'Host:\s*running' -and $st -match 'Web:\s*running') {
    Out-Item 'codexhost_running' 'ok' 'Host 和 Web 都在运行'
  } elseif ($st -match 'Host:\s*running') {
    Out-Item 'codexhost_running' 'warn' 'Host 在运行但 Web 未就绪'
  } else {
    $first = (($st -split "`r?`n") | Where-Object { $_.Trim() } | Select-Object -First 2) -join '；'
    Out-Item 'codexhost_running' 'warn' ("CodexHost 当前未运行：{0}" -f $first)
  }
} catch { Out-Item 'codexhost_running' 'warn' ("无法读取状态：{0}" -f $_.Exception.Message) }

if (Test-Path -LiteralPath $WorkspaceDir) {
  Out-Item 'workspace_dir' 'ok' ("工作区目录存在：{0}" -f $WorkspaceDir)
} else {
  Out-Item 'workspace_dir' 'warn' ("工作区目录尚不存在，部署时会自动创建：{0}" -f $WorkspaceDir)
}

try {
  if ($allFolders.Count -eq 0) { $allFolders = @('图片','分镜','剧本','聊天记录','视频','音频','文档','其他','沉淀') }
  $dayName = "{0}年{1}月{2}日" -f (Get-Date).Year, (Get-Date).Month, (Get-Date).Day
  $dayDir = Join-Path $WorkspaceDir $dayName
  $missing = @($allFolders | Where-Object { -not (Test-Path -LiteralPath (Join-Path $dayDir $_)) })
  if ($missing.Count -eq 0) {
    Out-Item 'archive_folders' 'ok' ("行业模板「{0}」：今日 {1} 个分类目录齐全（{2}）" -f $presetName, $allFolders.Count, ($allFolders -join '、'))
  } else {
    Out-Item 'archive_folders' 'warn' ("今日分类目录缺少 {0} 个：{1}（点一键部署自动补齐）" -f $missing.Count, ($missing -join '、'))
  }
} catch { Out-Item 'archive_folders' 'warn' ("检查今日分类目录失败：{0}" -f $_.Exception.Message) }

$procs = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue
$watcher = @($procs | Where-Object { $_.CommandLine -match 'image-sync-watcher\.ps1' })
$supervisor = @($procs | Where-Object { $_.CommandLine -match 'watcher-supervisor\.ps1' })
if ($watcher.Count -gt 0) { Out-Item 'watcher' 'ok' ("后台归档 watcher 运行中（PID {0}）" -f $watcher[0].ProcessId) }
else { Out-Item 'watcher' 'err' '后台归档 watcher 未运行（一键部署会启动）' }
if ($supervisor.Count -gt 0) { Out-Item 'supervisor' 'ok' ("守护监管运行中（PID {0}，watcher 挂了会自动拉起）" -f $supervisor[0].ProcessId) }
else { Out-Item 'supervisor' 'warn' '守护监管未运行（一键部署会启动）' }

try {
  $t = Get-ScheduledTask -TaskName 'CodexHost每日沉淀' -ErrorAction Stop
  $i = Get-ScheduledTaskInfo -TaskName 'CodexHost每日沉淀'
  if ($t.Settings.WakeToRun) { Out-Item 'task_review' 'ok' ("每日沉淀任务已就绪：每天 {0}，可唤醒电脑，下次 {1}" -f $ReviewTime, $i.NextRunTime) }
  else { Out-Item 'task_review' 'warn' ("任务存在但 WakeToRun 未开启，下次 {0}" -f $i.NextRunTime) }
} catch { Out-Item 'task_review' 'err' '计划任务「CodexHost每日沉淀」未注册（一键部署会创建）' }

try {
  $t2 = Get-ScheduledTask -TaskName 'CodexHost开机清锁' -ErrorAction Stop
  Out-Item 'task_lock' 'ok' ("开机清锁任务已就绪（状态 {0}，系统启动时自动清理过期锁）" -f $t2.State)
} catch { Out-Item 'task_lock' 'err' '计划任务「CodexHost开机清锁」未注册（一键部署会创建）' }

try {
  $pwr = (& powercfg.exe /a 2>&1 | Out-String)
  if ($pwr -match '(?m)^\s*休眠\s*$') { Out-Item 'hibernate' 'ok' '系统休眠已启用' }
  else { Out-Item 'hibernate' 'warn' '未检测到可用休眠（一键部署会尝试开启）' }
} catch { Out-Item 'hibernate' 'warn' '无法读取电源状态' }

try {
  $wl = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -ErrorAction Stop
  if ([string]$wl.AutoAdminLogon -eq '1') { Out-Item 'autologon' 'ok' ("自动登录已开启（{0}）" -f $wl.DefaultUserName) }
  else { Out-Item 'autologon' 'warn' '自动登录未开启（定时开机后可能停在登录界面）' }
} catch { Out-Item 'autologon' 'warn' '无法读取自动登录设置' }

$startupDir = [Environment]::GetFolderPath('Startup')
$startupLnk = Join-Path $startupDir 'CodexHost图片自动归档.lnk'
if (Test-Path -LiteralPath $startupLnk) {
  try {
    $sh = New-Object -ComObject WScript.Shell
    $sc = $sh.CreateShortcut($startupLnk)
    if ($sc.Arguments -match 'watcher-supervisor') { Out-Item 'startup_lnk' 'ok' '开机启动项已指向守护监管脚本' }
    else { Out-Item 'startup_lnk' 'warn' '开机启动项存在但还不是新版守护监管' }
  } catch { Out-Item 'startup_lnk' 'ok' '开机启动项存在' }
} else { Out-Item 'startup_lnk' 'err' '开机启动快捷方式不存在（一键部署会创建）' }

$desktopDir = [Environment]::GetFolderPath('Desktop')
if (Test-Path -LiteralPath (Join-Path $desktopDir '一键重开CodexHost.lnk')) { Out-Item 'desktop_once' 'ok' '桌面「一键重开CodexHost」快捷方式存在' }
else { Out-Item 'desktop_once' 'warn' '桌面「一键重开CodexHost」快捷方式不存在（一键部署会创建）' }

try {
  $raw = (& $chExe group list --format json 2>&1 | Out-String)
  $j = $raw | ConvertFrom-Json
  $rooms = @($j.rooms)
  $hit = $rooms | Where-Object { $_.title -eq $GroupName } | Select-Object -First 1
  if (-not $hit) { $hit = $rooms | Select-Object -First 1 }
  if ($hit) { Out-Item 'room' 'ok' ("已检测到群聊「{0}」（{1} 个成员）" -f $hit.title, $hit.memberCount) }
  else { Out-Item 'room' 'warn' '没有检测到群聊，请确认 CodexHost 已启动并已建群' }
} catch { Out-Item 'room' 'warn' '无法读取群聊列表（请确认 CodexHost 正在运行）' }

$biosVendor = ''
$biosModel = ''
try {
  $bk = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS' -ErrorAction SilentlyContinue
  if ($bk) { $biosVendor = [string]$bk.BaseBoardManufacturer; $biosModel = [string]$bk.BaseBoardProduct }
} catch {}
$marker = Join-Path $toolsDir 'bios-rtc-confirmed.txt'
if (Test-Path -LiteralPath $marker) {
  $mt = ''
  try { $mt = (Get-Item -LiteralPath $marker).LastWriteTime.ToString('yyyy-MM-dd HH:mm') } catch {}
  Out-Item 'bios_rtc' 'ok' ("BIOS 定时开机已人工确认（{0}；软件无法直接读取 BIOS，建议必要时进 BIOS 复核）" -f $mt)
} else {
  $board = ($biosVendor + ' ' + $biosModel).Trim()
  if (-not $board) { $board = '未知主板' }
  Out-Item 'bios_rtc' 'warn' ("软件无法读取/写入 BIOS RTC，请进 BIOS 确认：由 RTC 唤醒=开启，每天 {0}（主板：{1}）" -f $ReviewTime, $board)
}
Write-Output 'END|ok|done'