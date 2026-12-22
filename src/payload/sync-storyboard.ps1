# 分镜定稿自动归档（按日期归入：D:\Codex工作区\<日期>\分镜\分镜定稿.md）
# - 6.3分镜 出分镜时只聊天、不存档；草稿/讨论/过程版都不会生成文件
# - 用户在群里说「本段分镜确认」或明确说「确认」「ok」确认通过后：
#     * 取 6.3分镜 最近一条完整分镜正文
#     * 自动识别镜头号范围（如 镜头1~镜头4 → 镜头 1-4）
#     * 按“确认的这一批”作为一个小节，写进当天唯一的 分镜定稿.md 文件
# - 同一天再确认另一批（如 5-8）→ 追加同一文件的第二个小节，不会多出很多文件
# - 同一范围再次确认修订版 → 只更新对应小节，并在该小节下追加修订记录
$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if (-not $cfg) { $cfg = $null }
$ch        = "D:\CodexHost\bin\codexhost.exe"
$destRoot  = if ($cfg -and $cfg.workspace) { [string]$cfg.workspace } else { "D:\Codex工作区" }
$storyFolder = if ($cfg -and $cfg.storyboard) { [string]$cfg.storyboard } else { "分镜" }
$groupTitle = if ($cfg -and $cfg.group) { [string]$cfg.group } else { "导演工作室" }
$stateFile = "D:\CodexHost\tools\storyboard-sync-state.json"
$logFile   = "D:\CodexHost\tools\storyboard-sync.log"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Log([string]$msg) {
  try { [IO.File]::AppendAllText($logFile, ("[{0}] {1}`r`n" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg), $utf8NoBom) } catch {}
}
function ToLocal([string]$iso) {
  try { return ([DateTime]::Parse($iso)).ToLocalTime() } catch { return (Get-Date) }
}
function Render-DayFile($rs, [string]$dateTitle) {
  $dayDir = Join-Path $destRoot (Join-Path $dateTitle $storyFolder)
  if (-not (Test-Path -LiteralPath $dayDir)) { [IO.Directory]::CreateDirectory($dayDir) | Out-Null }
  $path = Join-Path $dayDir "分镜定稿.md"
  $secs = @($rs.sections | Where-Object { $_.date -eq $dateTitle } | Sort-Object { [long]$_.srcSeq })
  if ($secs.Count -eq 0) { return $path }
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine("# 分镜定稿（$dateTitle）")
  [void]$sb.AppendLine("")
  [void]$sb.AppendLine("> 来源：$groupTitle · 分镜成员　|　本文件包含当天已确认的所有分批分镜")
  [void]$sb.AppendLine("> 最近同步：$(Get-Date -Format 'yyyy-MM-dd HH:mm')")
  [void]$sb.AppendLine("")
  [void]$sb.AppendLine("---")
  foreach ($sec in $secs) {
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## $($sec.label)")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("> 确认：用户说「$($sec.confirmText)」（$($sec.confirmTime)）　|　来源：6.3分镜 第 $($sec.srcSeq) 条（$($sec.srcTime)）")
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
            [void]$h.sections.Add(@{ date = [string]$sec.date; key = [string]$sec.key; label = [string]$sec.label; srcSeq = [long]$sec.srcSeq; srcTime = [string]$sec.srcTime; confirmText = [string]$sec.confirmText; confirmTime = [string]$sec.confirmTime; content = [string]$sec.content; revisions = $revs })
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
    $strongConfirm = ($userText -match "本段分镜确认")
    $weakConfirm = ($userText -match '^(ok|okay|确认|可以|通过|没问题)[。.!！~～\s]*$') -or ($userText -match '^本段(确认|通过|ok)')
    if (-not ($strongConfirm -or $weakConfirm)) { continue }

    # 最近一条 6.3分镜 消息 = 这一批的正文
    $src = $null
    foreach ($prev in ($msgs | Where-Object { [long]$_.seq -lt $seq } | Sort-Object { [long]$_.seq } -Descending)) {
      if ($prev.senderType -eq "agent" -and ([string]$prev.senderName) -match "分镜" -and ([string]$prev.content).Length -ge 150) { $src = $prev; break }
    }
    if (-not $src) { Write-Log "群「$title」第 $seq 条出现确认口令，但前面没找到分镜正文，跳过"; continue }
    $srcContent = [string]$src.content
    $srcSeq = [long]$src.seq

    if (-not $strongConfirm) {
      if ($srcContent.Length -lt 800 -or $srcContent -notmatch '对标状态' -or $srcContent -notmatch '镜头|画面|景别|分镜') {
        Write-Log "群「$title」第 $seq 条口头确认（$userText），但第 $srcSeq 条不像完整分镜正文，暂不归档"
        continue
      }
    }

    $srcLocal = ToLocal $src.createdAt
    $confirmLocal = ToLocal $m.createdAt
    $dateTitle = "{0}年{1}月{2}日" -f $srcLocal.Year, $srcLocal.Month, $srcLocal.Day

    # 识别镜头号范围
    $range = $null
    $shotNums = @()
    foreach ($mm in [regex]::Matches($srcContent, '镜头\s*(\d+)')) { $shotNums += [int]$mm.Groups[1].Value }
    if ($shotNums.Count -gt 0) {
      $min = ($shotNums | Measure-Object -Minimum).Minimum
      $max = ($shotNums | Measure-Object -Maximum).Maximum
      if ($min -eq $max) { $range = "$min" } else { $range = "$min-$max" }
    }
    if (-not $range) {
      foreach ($prev in ($msgs | Where-Object { [long]$_.seq -lt $srcSeq -and $_.senderType -eq "user" } | Sort-Object { [long]$_.seq } -Descending | Select-Object -First 8)) {
        $mt = [regex]::Match([string]$prev.content, '(\d+)\s*(?:到|至|~|～|-|—)\s*(\d+)')
        if ($mt.Success) { $range = "$([int]$mt.Groups[1].Value)-$([int]$mt.Groups[2].Value)"; break }
      }
    }
    if ($range) { $key = $range; $label = "镜头 $range" } else { $key = "seg-$srcSeq"; $label = "一段（来源第 $srcSeq 条）" }

    # 同一天同一范围 → 更新该小节；否则追加新小节
    $existing = $null
    foreach ($sec in $rs.sections) { if ($sec.date -eq $dateTitle -and $sec.key -eq $key) { $existing = $sec; break } }
    if ($existing) {
      if ($existing.srcSeq -eq $srcSeq -and $existing.content -eq $srcContent) { Write-Log "群「$title」第 $seq 条重复确认同一版（$label），跳过"; continue }
      $existing.srcSeq = $srcSeq
      $existing.srcTime = $srcLocal.ToString("HH:mm")
      $existing.confirmText = $userText
      $existing.confirmTime = $confirmLocal.ToString("HH:mm")
      $existing.content = $srcContent
      [void]$existing.revisions.Add("$($srcLocal.ToString('yyyy-MM-dd HH:mm')) · 按群聊修订同步（第 $srcSeq 条，确认于 $($confirmLocal.ToString('HH:mm'))）")
      $path = Render-DayFile $rs $dateTitle
      Write-Log "群「$title」已更新 $dateTitle 分镜文件的「$label」小节：$path"
    } else {
      $revs = New-Object System.Collections.ArrayList
      [void]$revs.Add("$($srcLocal.ToString('yyyy-MM-dd HH:mm')) · 确认定稿存档（确认：$userText @ $($confirmLocal.ToString('HH:mm'))）")
      [void]$rs.sections.Add(@{ date = $dateTitle; key = $key; label = $label; srcSeq = $srcSeq; srcTime = $srcLocal.ToString("HH:mm"); confirmText = $userText; confirmTime = $confirmLocal.ToString("HH:mm"); content = $srcContent; revisions = $revs })
      $path = Render-DayFile $rs $dateTitle
      Write-Log "群「$title」已追加「$label」到 $dateTitle 分镜定稿：$path"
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