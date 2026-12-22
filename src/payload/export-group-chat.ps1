# 聊天记录增量导出：D:\Codex工作区\<日期>\聊天记录\<群名> 聊天记录.md
# 规则：每 20 分钟由守护脚本调用一次；只把“上次之后的新消息”按顺序追加到当天文件里；
#       没有新消息就什么都不做，不重写、不重复、不贴旧内容。
$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if (-not $cfg) { $cfg = $null }
$ch        = "D:\CodexHost\bin\codexhost.exe"
$destRoot  = if ($cfg -and $cfg.workspace) { [string]$cfg.workspace } else { "D:\Codex工作区" }
$chatFolder = if ($cfg -and $cfg.chats) { [string]$cfg.chats } else { "聊天记录" }
$stateFile = "D:\CodexHost\tools\chat-export-state.json"
$logFile   = "D:\CodexHost\tools\chat-export.log"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Log([string]$msg) {
  try { [IO.File]::AppendAllText($logFile, ("[{0}] {1}`r`n" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg), $utf8NoBom) } catch {}
}
function Clean-FileName([string]$s) {
  foreach ($c in [IO.Path]::GetInvalidFileNameChars()) { $s = $s.Replace([string]$c, "_") }
  return $s.Trim()
}
function Get-HarnessLabel([string]$handle) {
  if (-not $handle) { return "" }
  $h = ($handle -split "-")[0].ToLower()
  switch ($h) {
    "codex"       { return "Codex" }
    "antigravity" { return "Antigravity" }
    "doubao"      { return "豆包" }
    "claude"      { return "Claude" }
    "kimi"        { return "Kimi" }
    "deepseek"    { return "DeepSeek" }
    default       { return $handle }
  }
}

# ---------- 读状态（每个群导出到第几条） ----------
$state = @{ rooms = @{} }
if (Test-Path -LiteralPath $stateFile) {
  try {
    $j = [IO.File]::ReadAllText($stateFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($j.rooms) {
      foreach ($p in $j.rooms.PSObject.Properties) {
        $state.rooms[$p.Name] = @{ lastSeq = [long]$p.Value.lastSeq }
      }
    }
  } catch {}
}

try {
  $rooms = ((& $ch group list --format json 2>&1 | Out-String) | ConvertFrom-Json).rooms
} catch { Write-Log "group list 失败: $($_.Exception.Message)"; exit 1 }
if (-not $rooms) { exit 0 }

$ok = $true
foreach ($room in $rooms) {
  $rid = [string]$room.roomId
  $title = if ($room.title) { [string]$room.title } else { "群聊" }
  $safeTitle = Clean-FileName $title
  try {
    $msgs = @(((& $ch group read $rid --from 1 --limit 20000 --format json 2>&1 | Out-String) | ConvertFrom-Json).messages)
  } catch { Write-Log "读取群 $title 失败: $($_.Exception.Message)"; $ok = $false; continue }
  if ($msgs.Count -eq 0) { continue }

  $maxSeq = ($msgs | ForEach-Object { [long]$_.seq } | Measure-Object -Maximum).Maximum
  if (-not $state.rooms.ContainsKey($rid)) { $state.rooms[$rid] = @{ lastSeq = 0 } }
  $lastSeq = [long]$state.rooms[$rid].lastSeq
  if ($maxSeq -lt $lastSeq) { $lastSeq = 0 }   # 记录被重置/清空时从头来

  $newMsgs = @($msgs | Where-Object { [long]$_.seq -gt $lastSeq } | Sort-Object { [long]$_.seq })
  if ($newMsgs.Count -eq 0) { continue }   # 没有新消息：不碰文件

  $byDate = @{}
  foreach ($m in $newMsgs) {
    try { $local = ([DateTime]::Parse([string]$m.createdAt)).ToLocalTime() } catch { continue }
    $key = $local.ToString("yyyy-MM-dd")
    if (-not $byDate.ContainsKey($key)) { $byDate[$key] = New-Object System.Collections.ArrayList }
    [void]$byDate[$key].Add(@{ Time = $local; Msg = $m })
  }

  foreach ($key in ($byDate.Keys | Sort-Object)) {
    $items = @($byDate[$key] | Sort-Object { [long]$_.Msg.seq })
    $d = [DateTime]::ParseExact($key, "yyyy-MM-dd", [Globalization.CultureInfo]::InvariantCulture)
    $titleDate = "{0}年{1}月{2}日" -f $d.Year, $d.Month, $d.Day
    $destDir = Join-Path $destRoot (Join-Path $titleDate $chatFolder)
    if (-not (Test-Path -LiteralPath $destDir)) { [IO.Directory]::CreateDirectory($destDir) | Out-Null }
    $path = Join-Path $destDir ("{0} 聊天记录.md" -f $safeTitle)

    $sb = New-Object System.Text.StringBuilder
    if (-not (Test-Path -LiteralPath $path)) {
      [void]$sb.AppendLine("# $title · 聊天记录（$titleDate）")
      [void]$sb.AppendLine("")
      [void]$sb.AppendLine("> 群聊记录自动存档：每 20 分钟检查一次，只按顺序追加新消息（不重复导旧消息）")
      [void]$sb.AppendLine("")
      [void]$sb.AppendLine("---")
      [void]$sb.AppendLine("")
    }
    foreach ($it in $items) {
      $m = $it.Msg
      $t = $it.Time.ToString("HH:mm")
      if ($m.senderType -eq "user") { $who = "我（用户）" }
      elseif ($m.senderType -eq "agent") {
        $h = Get-HarnessLabel ([string]$m.senderHandle)
        $who = if ($h) { "$($m.senderName)（$h）" } else { "$($m.senderName)" }
      } else { $who = "系统" }
      [void]$sb.AppendLine("### $t · $who")
      [void]$sb.AppendLine("")
      $content = [string]$m.content
      if ($content) { [void]$sb.AppendLine($content.Trim()) }
      if ($m.attachments) {
        foreach ($att in @($m.attachments)) {
          $an = $att.name; $ap = $att.path
          if ($an) { [void]$sb.AppendLine(""); [void]$sb.AppendLine("📎 附件：``$an``" + $(if ($ap) { "（路径：$ap）" } else { "" })) }
        }
      }
      [void]$sb.AppendLine("")
      [void]$sb.AppendLine("---")
      [void]$sb.AppendLine("")
    }
    try {
      [IO.File]::AppendAllText($path, $sb.ToString(), $utf8NoBom)
    } catch { Write-Log "追加 $path 失败: $($_.Exception.Message)"; $ok = $false }
  }

  $state.rooms[$rid].lastSeq = [long]$maxSeq
  try {
    $timeStr = Get-Date -Format "HH:mm"
    Write-Log "群「$title」追加 $($newMsgs.Count) 条新消息（seq $($lastSeq + 1)..$maxSeq，$timeStr）"
  } catch {}
}

if ($ok) {
  try {
    $out = @{ rooms = @{}; lastExportAt = (Get-Date).ToString("o") }
    foreach ($k in $state.rooms.Keys) { $out.rooms[$k] = @{ lastSeq = $state.rooms[$k].lastSeq } }
    [IO.File]::WriteAllText($stateFile, ($out | ConvertTo-Json -Depth 6), $utf8NoBom)
  } catch { Write-Log "保存状态失败: $($_.Exception.Message)" }
}
exit $(if ($ok) { 0 } else { 1 })