# 常驻监听：
# 1) 每 20 秒把「导演工作室」群成员新生成的图片归档到 D:\Codex工作区\<日期>\图片
# 2) 每 20 分钟检查一次聊天记录：只把新消息按顺序追加到 D:\Codex工作区\<日期>\聊天记录（没新消息不动文件、不重复）
# 3) 每 20 秒监听群里的「本段分镜确认 / 确认 / ok」口令：确认后归档分镜定稿到当天\分镜\分镜定稿.md
# 4) 每 20 秒监听群里的「本段剧本确认」口令：确认后归档剧本定稿到当天\剧本\剧本定稿.md
$lock = "D:\CodexHost\tools\watcher.pid"
$log  = "D:\CodexHost\tools\watcher.log"
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
function Get-WatcherCfg {
  try { if (Test-Path -LiteralPath $cfgPath) { return ([IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json) } } catch {}
  return $null
}
if (Test-Path -LiteralPath $lock) {
  try {
    $oldPid = [int](Get-Content -LiteralPath $lock -Raw)
    $oldProc = Get-CimInstance Win32_Process -Filter "ProcessId=$oldPid" -ErrorAction SilentlyContinue
    if ($oldProc -and $oldProc.Name -eq 'powershell.exe' -and $oldProc.CommandLine -match 'image-sync-watcher') { exit }
  } catch {}
}
Set-Content -LiteralPath $lock -Value $PID -Encoding ASCII
$owner = "D:\CodexHost\tools\sync-group-images.ps1"
$videoSync = "D:\CodexHost\tools\sync-videos.ps1"
$chatExporter = "D:\CodexHost\tools\export-group-chat.ps1"
$storyboardSync = "D:\CodexHost\tools\sync-storyboard.ps1"
$scriptSync = "D:\CodexHost\tools\sync-script.ps1"
$dailyReview = "D:\CodexHost\tools\daily-review.ps1"
$autoShutdown = "D:\CodexHost\tools\check-auto-shutdown.ps1"
$lastChatSync = [DateTime]::MinValue
while ($true) {
  try { & $owner } catch {
    Add-Content -LiteralPath $log -Value ("[{0}] 图片ERR: {1}" -f (Get-Date -Format "HH:mm:ss"), $_.Exception.Message) -Encoding UTF8
  }
  try { & $videoSync } catch {
    Add-Content -LiteralPath $log -Value ("[{0}] 视频ERR: {1}" -f (Get-Date -Format "HH:mm:ss"), $_.Exception.Message) -Encoding UTF8
  }
  try {
    $now = Get-Date
    $needChat = (($now - $lastChatSync).TotalMinutes -ge 20)
    if ($needChat) {
      & $chatExporter
      $lastChatSync = Get-Date
    }
  } catch {
    Add-Content -LiteralPath $log -Value ("[{0}] 聊天记录ERR: {1}" -f (Get-Date -Format "HH:mm:ss"), $_.Exception.Message) -Encoding UTF8
  }
  $wcfg = Get-WatcherCfg
  $enableStory = if ($wcfg -and $null -ne $wcfg.enableStoryboard) { [bool]$wcfg.enableStoryboard } else { $true }
  $enableScript = if ($wcfg -and $null -ne $wcfg.enableScript) { [bool]$wcfg.enableScript } else { $true }
  try { if ($enableStory) { & $storyboardSync } } catch {
    Add-Content -LiteralPath $log -Value ("[{0}] 分镜归档ERR: {1}" -f (Get-Date -Format "HH:mm:ss"), $_.Exception.Message) -Encoding UTF8
  }
  try { & $dailyReview } catch {
    Add-Content -LiteralPath $log -Value ("[{0}] 每日复盘ERR: {1}" -f (Get-Date -Format "HH:mm:ss"), $_.Exception.Message) -Encoding UTF8
  }
  try { & $autoShutdown } catch {
    Add-Content -LiteralPath $log -Value ("[{0}] 自动关机ERR: {1}" -f (Get-Date -Format "HH:mm:ss"), $_.Exception.Message) -Encoding UTF8
  }
  try { if ($enableScript) { & $scriptSync } } catch {
    Add-Content -LiteralPath $log -Value ("[{0}] 剧本归档ERR: {1}" -f (Get-Date -Format "HH:mm:ss"), $_.Exception.Message) -Encoding UTF8
  }
  Start-Sleep -Seconds 20
}