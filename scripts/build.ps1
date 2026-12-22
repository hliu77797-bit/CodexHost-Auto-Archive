#requires -Version 7.0
<#
.SYNOPSIS
    编译并打包 CodexHost 自动归档助手（Windows 版）。
.DESCRIPTION
    使用 .NET Framework 4.x 自带的 csc.exe 编译 src\Program.cs，把 src\payload 下的脚本与模板作为内嵌资源打入 exe，
    然后在 dist 下生成单文件 exe 与发布 zip（解压后唯一根文件夹 CodexHost自动归档助手）。
.EXAMPLE
    pwsh -File .\scripts\build.ps1
#>
[CmdletBinding()]
param(
    [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$src = Join-Path $repo "src"
$payload = Join-Path $src "payload"
if (-not $OutDir) { $OutDir = Join-Path $repo "dist" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# 1) 查找 csc.exe（.NET Framework 4.x，Windows 10/11 自带）
$cscCandidates = @(
    "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe",
    "$env:WINDIR\Microsoft.NET\Framework\v4.0.30319\csc.exe"
)
$csc = $cscCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $csc) { throw "找不到 .NET Framework 4.x 的 csc.exe，请确认当前系统为 Windows 10/11 且已安装 .NET Framework 4.x。" }

$exeName = "CodexHost自动归档助手.exe"
$exePath = Join-Path $OutDir $exeName
if (Test-Path -LiteralPath $exePath) { Remove-Item -LiteralPath $exePath -Force }

# 2) 内嵌资源映射（与 Program.cs 中 PayloadMap 及 GetResourceText 的名字一一对应）
$resources = [ordered]@{
    "CodexHostArchive.syncGroupImages" = "sync-group-images.ps1"
    "CodexHostArchive.syncVideos"      = "sync-videos.ps1"
    "CodexHostArchive.exportGroupChat" = "export-group-chat.ps1"
    "CodexHostArchive.syncStoryboard"  = "sync-storyboard.ps1"
    "CodexHostArchive.syncScript"      = "sync-script.ps1"
    "CodexHostArchive.dailyReview"     = "daily-review.ps1"
    "CodexHostArchive.wakeReview"      = "wake-review.ps1"
    "CodexHostArchive.checkAutoShutdown" = "check-auto-shutdown.ps1"
    "CodexHostArchive.watcher"         = "image-sync-watcher.ps1"
    "CodexHostArchive.supervisor"      = "watcher-supervisor.ps1"
    "CodexHostArchive.startClean"      = "start-codexhost-clean.ps1"
    "CodexHostArchive.restartOnce"     = "restart-codexhost-once.ps1"
    "CodexHostArchive.deployApply"     = "deploy-apply.ps1"
    "CodexHostArchive.detect"          = "detect.ps1"
    "CodexHostArchive.agentsTemplate"  = "AGENTS.md.template"
    "CodexHostArchive.expTemplate"     = "经验库.md.template"
}

$cscArgs = @(
    "/nologo",
    "/target:winexe",
    "/platform:anycpu",
    "/optimize+",
    "/codepage:65001",
    "/out:$exePath",
    "/win32manifest:$(Join-Path $src 'app.manifest')",
    "/r:System.Windows.Forms.dll",
    "/r:System.Drawing.dll"
)
foreach ($name in $resources.Keys) {
    $file = Join-Path $payload $resources[$name]
    if (-not (Test-Path -LiteralPath $file)) { throw "缺少内嵌资源文件：$file" }
    $cscArgs += "/resource:$file,$name"
}
$cscArgs += (Join-Path $src "Program.cs")

Write-Host "Compiling with $csc ..."
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "csc 编译失败，退出码 $LASTEXITCODE" }
if (-not (Test-Path -LiteralPath $exePath)) { throw "编译未生成 exe：$exePath" }
Write-Host ("OK: {0} ({1} bytes)" -f $exePath, (Get-Item -LiteralPath $exePath).Length)

# 3) 制作发布 zip：解压后唯一根文件夹 CodexHost自动归档助手\，内含 exe 与使用说明.txt
$stageRoot = Join-Path $repo ("build\stage-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
$stageDir = Join-Path $stageRoot "CodexHost自动归档助手"
New-Item -ItemType Directory -Force -Path $stageDir | Out-Null
Copy-Item -LiteralPath $exePath -Destination (Join-Path $stageDir $exeName)
Copy-Item -LiteralPath (Join-Path $repo "docs\使用说明.txt") -Destination (Join-Path $stageDir "使用说明.txt")

$zipName = "CodexHost自动归档助手_v2.0_多行业模板.zip"
$zipPath = Join-Path $OutDir $zipName
if (Test-Path -LiteralPath $zipPath) {
    # 某些 Windows 环境对同名 zip 删除/覆盖会延迟生效，先重命名移走旧包再生成新包
    $oldDir = Join-Path $repo "build\old"
    New-Item -ItemType Directory -Force -Path $oldDir | Out-Null
    $oldPath = Join-Path $oldDir ($zipName + "." + (Get-Date -Format "yyyyMMddHHmmssfff") + ".bak")
    [IO.File]::Move($zipPath, $oldPath)
}
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stageRoot, $zipPath, [IO.Compression.CompressionLevel]::Optimal, $false)
try { [IO.Directory]::Delete($stageRoot, $true) } catch { }
Get-ChildItem -LiteralPath $OutDir -Filter "CSC*.TMP" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue

Write-Host ("ZIP: {0} ({1} bytes)" -f $zipPath, (Get-Item -LiteralPath $zipPath).Length)
Write-Host ("EXE SHA256: {0}" -f (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash)
Write-Host ("ZIP SHA256: {0}" -f (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash)
Write-Host "Build complete."