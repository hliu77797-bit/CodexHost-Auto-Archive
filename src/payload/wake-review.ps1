# 由 Windows 任务计划「CodexHost每日沉淀」每天 23:30 调用（带唤醒计算机）
# 职责：判断是否是“电脑刚被叫醒/刚开机” -> 写自动关机标记；确保守护进程在跑；立即触发一次每日复盘
$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$tools = "D:\CodexHost\tools"
$log   = Join-Path $tools "wake-review.log"
$flag  = Join-Path $tools "auto-shutdown.flag"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$cfg = $null
$cfgPath = Join-Path $tools "archive-config.json"
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
$rt = if ($cfg -and $cfg.reviewTime) { [string]$cfg.reviewTime } else { "23:30" }
$rtParts = $rt -split ':'
$reviewHour = [int]$rtParts[0]; $reviewMinute = [int]$rtParts[1]
function Write-Log([string]$msg) { try { [IO.File]::AppendAllText($log, ("[{0}] {1}`r`n" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg), $utf8NoBom) } catch {} }

$now = Get-Date
$sched = $now.Date.AddHours($reviewHour).AddMinutes($reviewMinute)
$autoWoke = $false
$reason = ""
# a) 近 15 分钟内是否有“计时器/RTC”唤醒事件（睡眠/休眠被定时叫醒）
try {
  $ev = Get-WinEvent -FilterHashtable @{ LogName='System'; ProviderName='Microsoft-Windows-Power-Troubleshooter'; Id=1; StartTime=$now.AddMinutes(-15) } -MaxEvents 1 -ErrorAction Stop
  if ($ev) {
    $msg = [string]$ev.Message
    $evTime = $ev.TimeCreated
    if ($msg -match '计时器|定时器|Timer|RTC|Real-Time|Alarm') {
      $autoWoke = $true; $reason = "定时唤醒事件: $($msg.Substring(0,[Math]::Min(60,$msg.Length)))"
    } elseif (($evTime -ge $sched.AddMinutes(-1)) -and ($evTime -le $sched.AddMinutes(6))) {
      $autoWoke = $true; $reason = "刚在 $rt 前后从低功耗唤醒: $($msg.Substring(0,[Math]::Min(60,$msg.Length)))"
    }
  }
} catch {}
# b) 23:30 前后 15 分钟内且系统刚启动（<10 分钟）→ 视为到点自动开机
$boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
$upMin = ($now - $boot).TotalMinutes
if ((-not $autoWoke) -and [Math]::Abs(($now - $sched).TotalMinutes) -le 15 -and $upMin -le 10) { $autoWoke = $true; $reason = "刚到 $rt 且开机仅 $([Math]::Round($upMin,1)) 分钟（视为定时开机）" }

if ($autoWoke) {
  $obj = @{ autoWoke = $true; reason = $reason; time = $now.ToString("o"); date = $now.ToString("yyyy-MM-dd"); bootAt = $boot.ToString("o") }
  [IO.File]::WriteAllText($flag, ($obj | ConvertTo-Json -Depth 4), $utf8NoBom)
  Write-Log "已写入自动关机标记：$reason"
} else {
  Write-Log "本次为正常唤醒/电脑本就在开机使用（开机 $([Math]::Round($upMin,1)) 分钟），不设置自动关机"
}

# 确保守护进程在跑（如果不在，通过启动文件夹快捷方式拉起）
$w = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'image-sync-watcher' }
if (-not $w) {
  $lnk = Join-Path ([Environment]::GetFolderPath('Startup')) "CodexHost图片自动归档.lnk"
  try { Start-Process explorer.exe -ArgumentList ('"' + $lnk + '"'); Start-Sleep -Seconds 4; Write-Log "守护进程未运行，已拉起" } catch { Write-Log "拉守护失败: $($_.Exception.Message)" }
}

# 立即运行一次每日复盘触发（内部有互斥锁和日期去重，重复调用安全）
try { & (Join-Path $tools "daily-review.ps1") } catch { Write-Log "daily-review 调用出错: $($_.Exception.Message)" }
exit 0