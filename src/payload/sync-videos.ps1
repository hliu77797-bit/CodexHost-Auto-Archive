# 自动把「导演工作室」群附件/CodexHost 上传的视频归档到 D:\Codex工作区\<日期>\视频\
# 由后台守护每 20 秒运行一次；按内容哈希去重，不会重复复制。
$ErrorActionPreference = "SilentlyContinue"
$cfgPath = Join-Path $PSScriptRoot "archive-config.json"
$cfg = $null
if (Test-Path -LiteralPath $cfgPath) { try { $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch {} }
if (-not $cfg) { $cfg = $null }
$attachRoot = "C:\Users\Administrator\.codexhost\web\attachments"
$destRoot   = if ($cfg -and $cfg.workspace) { [string]$cfg.workspace } else { "D:\Codex工作区" }
$videoFolder = if ($cfg -and $cfg.videos) { [string]$cfg.videos } else { "视频" }
$toolsDir   = "D:\CodexHost\tools"
$stateFile  = Join-Path $toolsDir "sync-videos-state.json"
$logFile    = Join-Path $toolsDir "sync-videos.log"

function Get-Sha256([string]$path) {
  try {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = [System.IO.File]::OpenRead($path)
    $bytes = $sha.ComputeHash($fs)
    $fs.Close(); $sha.Dispose()
    return ([BitConverter]::ToString($bytes)).Replace("-", "")
  } catch { return $null }
}
function Get-DayName($dt) { return ("{0}年{1}月{2}日" -f $dt.Year, $dt.Month, $dt.Day) }
function Write-Log([string]$msg) {
  try { Add-Content -LiteralPath $logFile -Value ("[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg) -Encoding UTF8 } catch {}
}

$state = @{ hashes = @{} }
if (Test-Path -LiteralPath $stateFile) {
  try {
    $j = Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($j.hashes) { foreach ($p in $j.hashes.PSObject.Properties) { $state.hashes[$p.Name] = [string]$p.Value } }
  } catch {}
}

# 所有日期文件夹里已有的视频哈希，避免重复
$existing = @{}
Get-ChildItem -LiteralPath $destRoot -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d{4}年\d{1,2}月\d{1,2}日$' } | ForEach-Object {
  $vidDir = Join-Path $_.FullName $videoFolder
  if (Test-Path -LiteralPath $vidDir) {
    Get-ChildItem -LiteralPath $vidDir -File -ErrorAction SilentlyContinue | ForEach-Object {
      $h = Get-Sha256 $_.FullName
      if ($h) { $existing[$h] = $_.FullName }
    }
  }
}

$exts = @(".mp4", ".mov", ".webm", ".mkv", ".avi", ".m4v", ".flv", ".wmv", ".mpeg", ".mpg")
if (Test-Path -LiteralPath $attachRoot) {
  Get-ChildItem -LiteralPath $attachRoot -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $exts -contains $_.Extension.ToLower() } | ForEach-Object {
    $h = Get-Sha256 $_.FullName
    if (-not $h) { return }
    if ($state.hashes.ContainsKey($h) -or $existing.ContainsKey($h)) {
      if ($existing.ContainsKey($h)) { $state.hashes[$h] = $existing[$h] }
      return
    }
    $localTime = $_.LastWriteTime
    $dayName = Get-DayName $localTime
    $destDir = Join-Path $destRoot (Join-Path $dayName $videoFolder)
    if (-not (Test-Path -LiteralPath $destDir)) { [IO.Directory]::CreateDirectory($destDir) | Out-Null }
    $safeName = "视频_{0}_{1}{2}" -f $localTime.ToString("yyyyMMdd-HHmmss"), $h.Substring(0, 6), $_.Extension.ToLower()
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
  $out = @{ hashes = $state.hashes }
  $out | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $stateFile -Encoding UTF8
} catch { Write-Log "保存状态失败: $($_.Exception.Message)" }