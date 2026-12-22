# 自动把「导演工作室」群成员生成的图片归档到 D:\Codex工作区\<日期>\图片\
# 由后台守护每 20 秒运行一次；按内容哈希去重，不会重复复制。
$ErrorActionPreference = "SilentlyContinue"
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if (-not $cfg) { $cfg = $null }
$readyFile = "C:\Users\Administrator\.codexhost\web-service-ready.json"
$genRoot   = "C:\Users\Administrator\.codex\generated_images"
$destRoot  = if ($cfg -and $cfg.workspace) { [string]$cfg.workspace } else { "D:\Codex工作区" }
$imageFolder = if ($cfg -and $cfg.images) { [string]$cfg.images } else { "图片" }
$groupTitle = if ($cfg -and $cfg.group) { [string]$cfg.group } else { "导演工作室" }
$toolsDir  = "D:\CodexHost\tools"
$stateFile = Join-Path $toolsDir "sync-images-state.json"
$logFile   = Join-Path $toolsDir "sync-images.log"

function Get-Sha256([string]$path) {
  try {
    $sha=[System.Security.Cryptography.SHA256]::Create()
    $fs=[System.IO.File]::OpenRead($path)
    $bytes=$sha.ComputeHash($fs)
    $fs.Close(); $sha.Dispose()
    return ([BitConverter]::ToString($bytes)).Replace("-","")
  } catch { return $null }
}
function Get-DayName($dt) { return ("{0}年{1}月{2}日" -f $dt.Year, $dt.Month, $dt.Day) }
function Write-Log([string]$msg) {
  try { Add-Content -LiteralPath $logFile -Value ("[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg) -Encoding UTF8 } catch {}
}

# 读取上次状态
$state = @{ threads = @(); hashes = @{} }
if (Test-Path -LiteralPath $stateFile) {
  try {
    $j = Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($j.threads) { $state.threads = @($j.threads) }
    if ($j.hashes) { foreach ($p in $j.hashes.PSObject.Properties) { $state.hashes[$p.Name] = [string]$p.Value } }
  } catch {}
}

# 通过 CodexHost 本地 RPC 动态拿群成员线程
$threads = @()
try {
  $w = Get-Content -LiteralPath $readyFile -Raw -Encoding UTF8 | ConvertFrom-Json
  $sess = $null
  Invoke-WebRequest -Uri $w.loginUrl -SessionVariable sess -UseBasicParsing -TimeoutSec 8 | Out-Null
  $body = @{ method = "codexhost/groups/list"; params = @{} } | ConvertTo-Json -Compress
  $resp = (Invoke-WebRequest -Uri "http://127.0.0.1:4400/api/ch/v1/rpc" -Method Post -Body ([Text.Encoding]::UTF8.GetBytes($body)) -ContentType "application/json; charset=utf-8" -WebSession $sess -UseBasicParsing -TimeoutSec 8).Content | ConvertFrom-Json
  $room = $resp.result.rooms | Where-Object { $_.title -eq $groupTitle } | Select-Object -First 1
  if (-not $room) { $room = $resp.result.rooms | Where-Object { $_.defaultCwd -eq $destRoot } | Select-Object -First 1 }
  if ($room) {
    foreach ($m in $room.members) {
      if ($m.threadId) { $threads += $m.threadId }
      if ($m.formerThreadIds) { foreach ($ft in $m.formerThreadIds) { if ($ft) { $threads += $ft } } }
    }
  }
} catch {}
$threads = @($threads | Select-Object -Unique)
if ($threads.Count -gt 0) { $state.threads = $threads }
else { $threads = @($state.threads) }

# 所有日期文件夹里已有的图片哈希，避免重复
$existing = @{}
Get-ChildItem -LiteralPath $destRoot -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d{4}年\d{1,2}月\d{1,2}日$' } | ForEach-Object {
  $imgDir = Join-Path $_.FullName $imageFolder
  if (Test-Path -LiteralPath $imgDir) {
    Get-ChildItem -LiteralPath $imgDir -File -ErrorAction SilentlyContinue | ForEach-Object {
      $h = Get-Sha256 $_.FullName
      if ($h) { $existing[$h] = $_.FullName }
    }
  }
}

$exts = @(".png", ".jpg", ".jpeg", ".webp", ".gif")
foreach ($tid in $threads) {
  $dir = Join-Path $genRoot $tid
  if (-not (Test-Path -LiteralPath $dir)) { continue }
  Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | Where-Object { $exts -contains $_.Extension.ToLower() } | ForEach-Object {
    $h = Get-Sha256 $_.FullName
    if (-not $h) { return }
    if ($state.hashes.ContainsKey($h) -or $existing.ContainsKey($h)) { $state.hashes[$h] = $(if ($existing.ContainsKey($h)) { $existing[$h] } else { $state.hashes[$h] }); return }
    $localTime = $_.LastWriteTime
    $dayName = Get-DayName $localTime
    $destDir = Join-Path $destRoot (Join-Path $dayName $imageFolder)
    if (-not (Test-Path -LiteralPath $destDir)) { [IO.Directory]::CreateDirectory($destDir) | Out-Null }
    $safeName = "出图_{0}_{1}{2}" -f $localTime.ToString("yyyyMMdd-HHmmss"), $h.Substring(0, 6), $_.Extension.ToLower()
    $dest = Join-Path $destDir $safeName
    try {
      Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
      $state.hashes[$h] = $dest
      $existing[$h] = $dest
      Write-Log "已归档: $($_.FullName) -> $dest"
    } catch { Write-Log "复制失败: $($_.FullName) :: $($_.Exception.Message)" }
  }
}

try {
  $out = @{ threads = @($state.threads); hashes = $state.hashes }
  $out | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $stateFile -Encoding UTF8
} catch { Write-Log "保存状态失败: $($_.Exception.Message)" }