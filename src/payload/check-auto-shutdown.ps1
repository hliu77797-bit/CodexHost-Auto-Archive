# 由守护进程每 20 秒调用：如果 auto-shutdown.flag 存在（说明电脑是到点被自动叫醒的），
# 并且当天 每日沉淀.md 已写出（复盘完成）且写完超过 60 秒，则执行自动关机。
$ErrorActionPreference = "SilentlyContinue"
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if (-not $cfg) { $cfg = $null }
$tools = "D:\CodexHost\tools"
$flag  = Join-Path $tools "auto-shutdown.flag"
$log   = Join-Path $tools "auto-shutdown.log"
$ws    = if ($cfg -and $cfg.workspace) { [string]$cfg.workspace } else { "D:\Codex工作区" }
$reviewFolder = if ($cfg -and $cfg.review) { [string]$cfg.review } else { "沉淀" }
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
function Write-Log([string]$msg) { try { [IO.File]::AppendAllText($log, ("[{0}] {1}`r`n" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg), $utf8NoBom) } catch {} }
if (-not (Test-Path -LiteralPath $flag)) { exit 0 }
try {
  $f = [IO.File]::ReadAllText($flag, [Text.Encoding]::UTF8) | ConvertFrom-Json
} catch { exit 0 }
$flagTime = $null
try { $flagTime = [DateTime]::Parse([string]$f.time) } catch { $flagTime = (Get-Item -LiteralPath $flag).LastWriteTime }
$now = Get-Date
if (($now - $flagTime).TotalHours -gt 3) {
  Write-Log "自动关机标记已超过 3 小时，作废删除（不关机）"
  Remove-Item -LiteralPath $flag -Force -ErrorAction SilentlyContinue
  exit 0
}
$dateKey = [string]$f.date
if (-not $dateKey) { $dateKey = $flagTime.ToString("yyyy-MM-dd") }
$d = [DateTime]::ParseExact($dateKey, "yyyy-MM-dd", [Globalization.CultureInfo]::InvariantCulture)
$titleDate = "{0}年{1}月{2}日" -f $d.Year, $d.Month, $d.Day
$outFile = Join-Path $ws (Join-Path $titleDate (Join-Path $reviewFolder "每日沉淀.md"))
if (-not (Test-Path -LiteralPath $outFile)) { exit 0 }
$mi = Get-Item -LiteralPath $outFile
if ($mi.LastWriteTime -lt $flagTime) { exit 0 }
if (($now - $mi.LastWriteTime).TotalSeconds -lt 60) { exit 0 }

# 条件满足：复盘完成，电脑是自动叫醒的 → 自动休眠（等同关机、断电；同时支持次日 23:30 的 WakeToRun 定时唤醒）
Write-Log "复盘已完成（$outFile），执行自动休眠"
Remove-Item -LiteralPath $flag -Force -ErrorAction SilentlyContinue
& shutdown.exe /h
exit 0