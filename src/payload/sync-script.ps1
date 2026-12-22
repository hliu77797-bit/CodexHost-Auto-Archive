# 剧本定稿自动归档（按日期归入：D:\Codex工作区\<日期>\剧本\剧本定稿.md）
# - 剧本草稿/讨论/修改过程都不存档
# - 用户明确在群里说「本段剧本确认」→ 取确认前最近一条剧本正文（来源可以是 Kimi / Gemini / 哈吉米 剧本 等写剧本的成员，排除 6.3分镜 / 6.2出图 / deepseek 杂活）
# - 按场次（第X场）分成小节写进当天唯一的 剧本定稿.md；同一天后续确认的批次追加同一文件
# - 同场次再次确认修订版 → 更新对应小节并在小节下追加修订记录
$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if (-not $cfg) { $cfg = $null }
$ch        = "D:\CodexHost\bin\codexhost.exe"
$destRoot  = if ($cfg -and $cfg.workspace) { [string]$cfg.workspace } else { "D:\Codex工作区" }
$scriptFolder = if ($cfg -and $cfg.script) { [string]$cfg.script } else { "剧本" }
$groupTitle = if ($cfg -and $cfg.group) { [string]$cfg.group } else { "导演工作室" }
$stateFile = "D:\CodexHost\tools\script-sync-state.json"
$logFile   = "D:\CodexHost\tools\script-sync.log"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Log([string]$msg) {
  try { [IO.File]::AppendAllText($logFile, ("[{0}] {1}`r`n" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg), $utf8NoBom) } catch {}
}
function ToLocal([string]$iso) {
  try { return ([DateTime]::Parse($iso)).ToLocalTime() } catch { return (Get-Date) }
}
function Is-ScriptAuthor($m) {
  $n = [string]$m.senderName
  if ($n -match '分镜|出图|杂活|deepseek') { return $false }
  return $true
}
function Get-ScriptSource($msgs, [long]$seq) {
  $cands = @($msgs | Where-Object { [long]$_.seq -lt $seq -and $_.senderType -eq "agent" } | Sort-Object { [long]$_.seq } -Descending)
  foreach ($c in $cands) {
    $body = [string]$c.content
    if ($body.Length -lt 150) { continue }
    if (-not (Is-ScriptAuthor $c)) { continue }
    if ($body -match '^\s*$') { continue }
    return $c
  }
  return $null
}
function Render-DayFile($rs, [string]$dateTitle) {
  $dayDir = Join-Path $destRoot (Join-Path $dateTitle $scriptFolder)
  if (-not (Test-Path -LiteralPath $dayDir)) { [IO.Directory]::CreateDirectory($dayDir) | Out-Null }
  $path = Join-Path $dayDir "剧本定稿.md"
  $secs = @($rs.sections | Where-Object { $_.date -eq $dateTitle } | Sort-Object { [long]$_.srcSeq })
  if ($secs.Count -eq 0) { return $path }
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine("# 剧本定稿（$dateTitle）")
  [void]$sb.AppendLine("")
  [void]$sb.AppendLine("> 来源：$groupTitle · 编剧成员　|　本文件包含当天已确认的所有场次/分段")
  [void]$sb.AppendLine("> 最近同步：$(Get-Date -Format 'yyyy-MM-dd HH:mm')")
  [void]$sb.AppendLine("")
  [void]$sb.AppendLine("---")
  foreach ($sec in $secs) {
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## $($sec.label)")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("> 确认：用户说「$($sec.confirmText)」（$($sec.confirmTime)）　|　来源：$($sec.srcSender) 第 $($sec.srcSeq) 条（$($sec.srcTime)）")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine(([string]$sec.content).Trim())
    if ($sec.revisions -and @($sec.revisions).Count -gt 0) {
      [void]$sb.AppendLine("")
      [void]$sb.AppendLine("### 修订记录")
      [void]$sb.AppendLine("")
      foreach ($rv in @($sec.revisions)) { [void]$sb.AppendLine("- $($rv)") }
    }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("---")
  }
  [IO.File]::WriteAllText($path, $sb.ToString(), $utf8NoBom)
  return $path
}

# ---------- 读状态 ----------
$state = @{ rooms = @{} }
if (Test-Path -LiteralPath $stateFile) {
  try {
    $j = [IO.File]::ReadAllText($stateFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($j.rooms) {
      foreach ($p in $j.rooms.PSObject.Properties) {
        $r = $p.Value
        $h = @{ lastSeq = 0; sections = New-Object System.Collections.ArrayList }
        if ($r.lastSeq) { $h.lastSeq = [long]$r.lastSeq }
        if ($r.sections) {
          foreach ($sec in @($r.sections)) {
            $revs = New-Object System.Collections.ArrayList
            foreach ($rv in @($sec.revisions)) { if ($null -ne $rv) { [void]$revs.Add([string]$rv) } }
            [void]$h.sections.Add(@{ date = [string]$sec.date; key = [string]$sec.key; label = [string]$sec.label; srcSeq = [long]$sec.srcSeq; srcTime = [string]$sec.srcTime; srcSender = [string]$sec.srcSender; confirmText = [string]$sec.confirmText; confirmTime = [string]$sec.confirmTime; content = [string]$sec.content; revisions = $revs })
          }
        }
        $state.rooms[$p.Name] = $h
      }
    }
  } catch { Write-Log "读状态失败: $($_.Exception.Message)" }
}

# ---------- 拿群列表 ----------
try {
  $rooms = ((& $ch group list --format json 2>&1 | Out-String) | ConvertFrom-Json).rooms
} catch { Write-Log "group list 失败: $($_.Exception.Message)"; exit 1 }
if (-not $rooms) { exit 0 }

foreach ($room in $rooms) {
  $rid = $room.roomId
  $title = if ($room.title) { $room.title } else { "群聊" }
  try {
    $msgs = @(((& $ch group read $rid --from 1 --limit 20000 --format json 2>&1 | Out-String) | ConvertFrom-Json).messages)
  } catch { Write-Log "读取群 $title 失败: $($_.Exception.Message)"; continue }
  if ($msgs.Count -eq 0) { continue }

  if (-not $state.rooms.ContainsKey($rid)) {
    $state.rooms[$rid] = @{ lastSeq = [long]$msgs[-1].seq; sections = New-Object System.Collections.ArrayList }
    Write-Log "初始化群「$title」基线 lastSeq=$($msgs[-1].seq)"
    continue
  }
  $rs = $state.rooms[$rid]
  if (-not $rs.lastSeq) { $rs.lastSeq = 0 }
  if (-not $rs.sections) { $rs.sections = New-Object System.Collections.ArrayList }

  $newMsgs = @($msgs | Where-Object { [long]$_.seq -gt [long]$rs.lastSeq } | Sort-Object { [long]$_.seq })
  foreach ($m in $newMsgs) {
    if ($m.senderType -ne "user") { continue }
    $seq = [long]$m.seq
    $userText = ([string]$m.content).Trim()
    $strongConfirm = ($userText -match '本段剧本确认|确认本段剧本|确认当前剧本|当前剧本确认')
    $weakConfirm = ($userText -match '^(ok|okay|确认|可以|通过|没问题)[。.!！~～\s]*$') -or ($userText -match '^本段(确认|通过|ok)')
    if (-not ($strongConfirm -or $weakConfirm)) { continue }

    $src = Get-ScriptSource $msgs $seq
    if (-not $src) { Write-Log "群「$title」第 $seq 条出现确认口令（$userText），但前面没找到剧本正文，跳过"; continue }
    $srcContent = [string]$src.content
    $srcSeq = [long]$src.seq

    if (-not $strongConfirm) {
      # 口头确认（ok/确认/没问题）时防止误吞分镜：最近一条实质消息必须就是这条剧本正文，且正文不能像分镜
      $laterSubstantial = @($msgs | Where-Object { [long]$_.seq -gt $srcSeq -and [long]$_.seq -lt $seq -and $_.senderType -eq "agent" -and ([string]$_.content).Length -ge 150 })
      $looksScript = ($srcContent.Length -ge 300) -and ($srcContent -notmatch '对标状态') -and ($srcContent -notmatch '镜头\s*\d+\s*[｜|]') -and ($srcContent -match '(?m)^\s*[#【\[]*\s*第\s*[0-9一二三四五六七八九十百零两]+\s*[场段]|场次|内景|外景|INT\.|EXT\.|[：:]\s*$')
      if ($laterSubstantial.Count -gt 0 -or -not $looksScript) {
        Write-Log "群「$title」第 $seq 条口头确认（$userText），但最近内容不像剧本正文（可能是分镜或闲聊确认），暂不归档剧本"
        continue
      }
    }
    $srcLocal = ToLocal $src.createdAt
    $confirmLocal = ToLocal $m.createdAt
    $dateTitle = "{0}年{1}月{2}日" -f $srcLocal.Year, $srcLocal.Month, $srcLocal.Day

    # 识别场次
    $scenes = @(); $unit = "场"
    foreach ($mm in [regex]::Matches($srcContent, '第\s*([0-9一二三四五六七八九十百零两]+)\s*场')) { $scenes += $mm.Groups[1].Value }
    if ($scenes.Count -eq 0) {
      $unit = "段"
      foreach ($mm in [regex]::Matches($srcContent, '(?m)^\s*[#【\[]*\s*第\s*([0-9一二三四五六七八九十百零两]+)\s*段')) { $scenes += $mm.Groups[1].Value }
    }
    if ($scenes.Count -gt 0) {
      $first = $scenes[0]; $last = $scenes[-1]
      if ($first -eq $last) { $key = "第${first}${unit}"; $label = "第${first}${unit}" }
      else { $key = "第${first}${unit}-第${last}${unit}"; $label = "第${first}${unit} — 第${last}${unit}" }
    } else {
      $key = "seg-$srcSeq"; $label = "一段（来源第 $srcSeq 条）"
    }

    $existing = $null
    foreach ($sec in $rs.sections) { if ($sec.date -eq $dateTitle -and $sec.key -eq $key) { $existing = $sec; break } }
    if ($existing) {
      if ($existing.srcSeq -eq $srcSeq -and $existing.content -eq $srcContent) { Write-Log "群「$title」第 $seq 条重复确认同一版剧本（$label），跳过"; continue }
      $existing.srcSeq = $srcSeq
      $existing.srcTime = $srcLocal.ToString("HH:mm")
      $existing.srcSender = [string]$src.senderName
      $existing.confirmText = $userText
      $existing.confirmTime = $confirmLocal.ToString("HH:mm")
      $existing.content = $srcContent
      [void]$existing.revisions.Add("$($srcLocal.ToString('yyyy-MM-dd HH:mm')) · 按群聊修订同步（第 $srcSeq 条，确认于 $($confirmLocal.ToString('HH:mm'))）")
      $path = Render-DayFile $rs $dateTitle
      Write-Log "群「$title」已更新 $dateTitle 剧本定稿的「$label」小节：$path"
    } else {
      $revs = New-Object System.Collections.ArrayList
      [void]$revs.Add("$($srcLocal.ToString('yyyy-MM-dd HH:mm')) · 确认定稿存档（确认：$userText @ $($confirmLocal.ToString('HH:mm'))）")
      [void]$rs.sections.Add(@{ date = $dateTitle; key = $key; label = $label; srcSeq = $srcSeq; srcTime = $srcLocal.ToString("HH:mm"); srcSender = [string]$src.senderName; confirmText = $userText; confirmTime = $confirmLocal.ToString("HH:mm"); content = $srcContent; revisions = $revs })
      $path = Render-DayFile $rs $dateTitle
      Write-Log "群「$title」已追加「$label」到 $dateTitle 剧本定稿：$path"
    }
  }

  $maxSeq = ($msgs | ForEach-Object { [long]$_.seq } | Measure-Object -Maximum).Maximum
  if ($maxSeq) { $rs.lastSeq = [long]$maxSeq }
}

# ---------- 保存状态 ----------
try {
  $out = @{ rooms = @{} }
  foreach ($k in $state.rooms.Keys) {
    $r = $state.rooms[$k]
    $out.rooms[$k] = @{ lastSeq = $r.lastSeq; sections = @($r.sections) }
  }
  [IO.File]::WriteAllText($stateFile, ($out | ConvertTo-Json -Depth 12), $utf8NoBom)
} catch { Write-Log "保存状态失败: $($_.Exception.Message)" }