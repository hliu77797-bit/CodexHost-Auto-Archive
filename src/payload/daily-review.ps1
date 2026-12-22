# 每日沉淀触发器：每天 23:30 自动 @每日复盘员（codex-3），让它读当天/滚动时间段的群聊与正式产出，写 沉淀\每日沉淀.md 并合并 经验库.md
# 由 image-sync-watcher.ps1 每 20 秒调用一次；通过状态文件保证同一天只触发一次；电脑关机错过时开机后自动补触发。
$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if (-not $cfg) { $cfg = $null }
$ch        = "D:\CodexHost\bin\codexhost.exe"
$room      = "AUTO"
$roomTitle = if ($cfg -and $cfg.group) { [string]$cfg.group } else { "导演工作室" }
$reviewer  = if ($cfg -and $null -ne $cfg.reviewer) { [string]$cfg.reviewer } else { "@codex-3" }
$workspace = if ($cfg -and $cfg.workspace) { [string]$cfg.workspace } else { "D:\Codex工作区" }
$reviewFolder = if ($cfg -and $cfg.review) { [string]$cfg.review } else { "沉淀" }
$chatFolder = if ($cfg -and $cfg.chats) { [string]$cfg.chats } else { "聊天记录" }
$allFolders = @()
if ($cfg -and $cfg.allFolders) { $allFolders = @($cfg.allFolders | ForEach-Object { [string]$_ } | Where-Object { $_ }) }
if ($allFolders.Count -eq 0) { $allFolders = @("图片","分镜","剧本","聊天记录","视频","音频","文档","其他","沉淀") }
$toolsDir  = "D:\CodexHost\tools"
if (-not $reviewer) { exit 0 }
if (-not $room -or $room -eq "AUTO") {
  try {
    $rs = ((& $ch group list --format json 2>&1 | Out-String) | ConvertFrom-Json).rooms
    $found = $rs | Where-Object { $_.title -eq $roomTitle } | Select-Object -First 1
    if (-not $found) { $found = $rs | Select-Object -First 1 }
    if ($found) { $room = [string]$found.roomId }
  } catch {}
}
$stateFile = Join-Path $toolsDir "review-state.json"
$logFile   = Join-Path $toolsDir "review-trigger.log"
$inputDir  = Join-Path $toolsDir "review-inputs"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$reviewMinutes = 23 * 60 + 30

$lockFile = Join-Path $toolsDir "daily-review.lock"
function Release-ReviewLock { try { Remove-Item -LiteralPath $lockFile -Force -ErrorAction SilentlyContinue } catch {} }
try {
  $lfs = [IO.File]::Open($lockFile, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
  $lfs.Close()
} catch {
  try { if (((Get-Date) - (Get-Item -LiteralPath $lockFile).LastWriteTime).TotalSeconds -gt 120) { Remove-Item -LiteralPath $lockFile -Force } } catch {}
  exit 0
}

function Write-Log([string]$msg) {
  try { [IO.File]::AppendAllText($logFile, ("[{0}] {1}`r`n" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg), $utf8NoBom) } catch {}
}
function ToLocal([string]$iso) { try { return ([DateTime]::Parse($iso)).ToLocalTime() } catch { return (Get-Date) } }
function Get-HarnessLabel([string]$handle) {
  if (-not $handle) { return "" }
  $h = ($handle -split "-")[0].ToLower()
  switch ($h) {
    "codex" { return "Codex" } "antigravity" { return "Antigravity" } "doubao" { return "豆包" }
    "claude" { return "Claude" } "kimi" { return "Kimi" } "deepseek" { return "DeepSeek" }
    default { return $handle }
  }
}

# ---------- 读状态 ----------
$state = @{ lastReviewedDate = ""; lastCutoffAt = ""; lastAttemptAt = "" }
if (Test-Path -LiteralPath $stateFile) {
  try {
    $j = [IO.File]::ReadAllText($stateFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($j.lastReviewedDate) { $state.lastReviewedDate = [string]$j.lastReviewedDate }
    if ($j.lastCutoffAt) { $state.lastCutoffAt = [string]$j.lastCutoffAt }
    if ($j.lastAttemptAt) { $state.lastAttemptAt = [string]$j.lastAttemptAt }
  } catch {}
}

$now = Get-Date
$minutesNow = $now.Hour * 60 + $now.Minute
if ($minutesNow -ge $reviewMinutes) { $target = $now.Date } else { $target = $now.Date.AddDays(-1) }
$targetKey = $target.ToString("yyyy-MM-dd")
if ($state.lastReviewedDate -eq $targetKey) { Release-ReviewLock; exit 0 }

# 失败后退避 5 分钟再试，避免每 20 秒狂刷
if ($state.lastAttemptAt) {
  try { if (($now - [DateTime]::Parse($state.lastAttemptAt)).TotalMinutes -lt 5 -and $now.ToString("yyyy-MM-dd") -eq ([DateTime]::Parse($state.lastAttemptAt)).ToString("yyyy-MM-dd")) { Release-ReviewLock; exit 0 } } catch {}
}

$state.lastAttemptAt = $now.ToString("o")
function Save-State {
  try { [IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json -Depth 5), $utf8NoBom) } catch {}
}
function Fail([string]$msg) { Write-Log $msg; Save-State; Release-ReviewLock; exit 1 }

# 先把最新的聊天记录追加到当天归档，确保复盘素材齐全
try { & (Join-Path $toolsDir "export-group-chat.ps1") } catch { Write-Log "触发前刷新聊天记录出错: $($_.Exception.Message)" }

# 时间范围：上次复盘截止 → 现在
$rangeEnd = $now
$rangeStart = $null
if ($state.lastCutoffAt) { try { $rangeStart = [DateTime]::Parse($state.lastCutoffAt) } catch {} }
if (-not $rangeStart) { $rangeStart = $target.Date }
if ($rangeStart -gt $rangeEnd) { $rangeStart = $target.Date }

$titleDate = "{0}年{1}月{2}日" -f $target.Year, $target.Month, $target.Day
$dayDir = Join-Path $workspace $titleDate
$sinkDir = Join-Path $dayDir $reviewFolder
if (-not (Test-Path -LiteralPath $sinkDir)) { [IO.Directory]::CreateDirectory($sinkDir) | Out-Null }
if (-not (Test-Path -LiteralPath $inputDir)) { [IO.Directory]::CreateDirectory($inputDir) | Out-Null }

# ---------- 生成复盘输入快照（群聊切片 + 当天产出清单） ----------
try {
  $msgs = @(((& $ch group read $room --from 1 --limit 20000 --format json 2>&1 | Out-String) | ConvertFrom-Json).messages)
} catch { Fail "读取群聊失败: $($_.Exception.Message)" }

$inRange = @()
foreach ($m in $msgs) {
  $t = ToLocal ([string]$m.createdAt)
  if ($t -ge $rangeStart -and $t -le $rangeEnd) { $inRange += @{ Time = $t; Msg = $m } }
}
$inRange = @($inRange | Sort-Object { [long]$_.Msg.seq })

$inPath = Join-Path $inputDir ("复盘输入_{0}.md" -f $targetKey)
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("# 每日沉淀 · 复盘输入（$titleDate）")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("- 复盘日期：$titleDate")
[void]$sb.AppendLine("- 时间范围：$($rangeStart.ToString('yyyy-MM-dd HH:mm')) ～ $($rangeEnd.ToString('yyyy-MM-dd HH:mm'))")
[void]$sb.AppendLine("- 消息数量：$($inRange.Count) 条")
[void]$sb.AppendLine("- 工作区：$workspace")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("## 一、本时段群聊记录")
[void]$sb.AppendLine("")
if ($inRange.Count -eq 0) {
  [void]$sb.AppendLine("（本时段没有新的群聊消息）")
} else {
  foreach ($it in $inRange) {
    $m = $it.Msg
    $t = $it.Time.ToString("MM-dd HH:mm")
    if ($m.senderType -eq "user") { $who = "我（用户）" }
    elseif ($m.senderType -eq "agent") {
      $h = Get-HarnessLabel ([string]$m.senderHandle)
      $who = if ($h) { "$($m.senderName)（$h）" } else { "$([string]$m.senderName)" }
    } else { $who = "系统" }
    [void]$sb.AppendLine("### [$t] $who")
    [void]$sb.AppendLine("")
    $c = [string]$m.content
    if ($c) { [void]$sb.AppendLine($c.Trim()) }
    if ($m.attachments) {
      foreach ($att in @($m.attachments)) { if ($att.name) { [void]$sb.AppendLine("📎 附件：$($att.name)") } }
    }
    [void]$sb.AppendLine("")
  }
}
[void]$sb.AppendLine("## 二、当天正式产出清单（已归档）")
[void]$sb.AppendLine("")
foreach ($folder in $allFolders) {
  if ($folder -eq $reviewFolder) { continue }
  $fd = Join-Path $dayDir $folder
  $files = @()
  if (Test-Path -LiteralPath $fd) { $files = @(Get-ChildItem -LiteralPath $fd -File -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) }
  $preview = '（暂无）'
  if ($files.Count -gt 0) {
    $preview = (($files | Select-Object -First 20) -join '、')
    if ($files.Count -gt 20) { $preview = $preview + " 等共 $($files.Count) 个" }
  }
  [void]$sb.AppendLine("- ${folder}（$($files.Count) 个）：$preview")
}
$chatFile = Join-Path $dayDir (Join-Path $chatFolder ("{0} 聊天记录.md" -f $roomTitle))
if (Test-Path -LiteralPath $chatFile) { [void]$sb.AppendLine("- 当天聊天记录：$chatFile") } else { [void]$sb.AppendLine("- 当天聊天记录文件未生成，使用上方群聊切片即可") }
[void]$sb.AppendLine("")
[void]$sb.AppendLine("> 提示：本文件由后台脚本自动生成；若时间范围跨天（例如上次复盘在昨天 23:30），以本文件的群聊切片为准，不要重复计算之前已复盘过的内容。")
try { [IO.File]::WriteAllText($inPath, $sb.ToString(), $utf8NoBom) } catch { Fail "写复盘输入失败: $($_.Exception.Message)" }

# ---------- 组装发给 每日复盘员 的指令 ----------
$outFile = Join-Path $sinkDir "每日沉淀.md"
$expFile = Join-Path $workspace "经验库.md"
$msg = @"
请做「$titleDate」的复盘。

【复盘时间范围】$($rangeStart.ToString('yyyy-MM-dd HH:mm')) ～ $($rangeEnd.ToString('yyyy-MM-dd HH:mm'))
【先读复盘输入】$inPath （含本时段完整群聊记录 + 当天正式产出清单）
【当天工作区目录】$dayDir
【分类文件夹】$($allFolders -join '、')
【输出文件（必须写）】
- 每日沉淀：$outFile
- 长期经验库（自动合并去重）：$expFile
【要求】
1. 在后台静默完成，不要弹出或干扰用户操作。
2. 复盘内容：今天产出了什么 / 哪些做法有效及为什么 / 踩坑与修正 / 可复用的方法或模板 / 对明天的建议 / 值得沉淀进长期经验库的条目。
3. 只读不改：不要修改各分类文件夹里的归档文件和聊天记录；不要擅自改 AGENTS.md 或群规则，对规则的建议写进复盘里即可。
4. 完成后在群里只回一句简短回执：已沉淀到 $outFile。
"@
$msgPath = Join-Path $toolsDir "review-last-message.txt"
try { [IO.File]::WriteAllText($msgPath, $msg, $utf8NoBom) } catch {}

if ($args -contains "-DryRun") { Write-Log "DRY-RUN 将触发复盘：$titleDate 范围 $($rangeStart.ToString('HH:mm'))~$($rangeEnd.ToString('HH:mm')) 输入=$inPath"; Release-ReviewLock; exit 0 }

try {
  $out = (& $ch group post $room --to $reviewer --message-file $msgPath --format text 2>&1 | Out-String)
  $code = $LASTEXITCODE
} catch { Fail "发送复盘指令失败: $($_.Exception.Message)" }
if ($code -ne 0 -or ($out -match '(?im)^\s*(error|错误|failed|失败)\b') -or ($out -match '(?i)not found|unknown member|no such|拒绝|denied')) {
  Fail ("发送复盘指令失败(code=$code): " + ($out.Trim() -replace '\s+', ' '))
}

$state.lastReviewedDate = $targetKey
$state.lastCutoffAt = $now.ToString("o")
$state.lastAttemptAt = $now.ToString("o")
[IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json -Depth 5), $utf8NoBom)
Write-Log "已触发每日复盘：$titleDate，范围 $($rangeStart.ToString('yyyy-MM-dd HH:mm')) ～ $($rangeEnd.ToString('yyyy-MM-dd HH:mm'))，输出 $outFile"
Release-ReviewLock
exit 0
