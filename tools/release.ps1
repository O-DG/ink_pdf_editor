# Builds the program and publishes it as a GitHub release that the update check finds:
#   InkPdfSetup.exe  the program itself (run under this name it installs itself)
#   update.txt       "version sha256" of InkPdfSetup.exe
# usage: tools\release.ps1 [-Version x.y.z] [-Target branch] [-DryRun]
#   -Version  writes the new version into src\version.s first (commit that change afterwards)
param([string]$Version, [string]$Target = 'main', [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$repo = 'O-DG/ink_pdf_viewer'
$vfile = "$root\src\version.s"
if ($Version) {
  if ($Version -notmatch '^(\d+)\.(\d+)\.(\d+)$') { throw "버전은 1.2.3 형식이어야 합니다: $Version" }
  $t = [IO.File]::ReadAllText($vfile)
  $t = $t -replace '\.ascii "[\d.]+"', ".ascii `"$Version`"" -replace 'VER_MAJOR,\d+', "VER_MAJOR,$($Matches[1])" `
          -replace 'VER_MINOR,\d+', "VER_MINOR,$($Matches[2])" -replace 'VER_PATCH,\d+', "VER_PATCH,$($Matches[3])"
  [IO.File]::WriteAllText($vfile, $t)
}
$m = Select-String -Path $vfile -Pattern '\.ascii "(\d+)\.(\d+)\.(\d+)"'
if (-not $m) { throw 'src\version.s에서 버전을 찾지 못했습니다' }
$g = $m.Matches[0].Groups
$ver = "$($g[1].Value).$($g[2].Value).$($g[3].Value)"

if (-not $DryRun) {          # before building: is this version already out?
  $tags = & gh release list -R $repo --limit 1000 --json tagName -q '.[].tagName'
  if ($LASTEXITCODE) { throw 'gh로 릴리스 목록을 읽지 못했습니다 (gh auth status 확인)' }
  if ($tags -contains "v$ver") {
    $next = "$($g[1].Value).$($g[2].Value).$([int]$g[3].Value + 1)"
    Write-Host "v$ver 은(는) 이미 릴리스되어 있습니다. 새 버전으로 올리세요. 예:" -ForegroundColor Yellow
    Write-Host "  tools\release.ps1 -Version $next"
    exit 1
  }
}

& "$root\build.ps1"
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
Copy-Item "$root\build\inkpdf.exe" "$dist\InkPdfSetup.exe" -Force
$sha = (Get-FileHash "$dist\InkPdfSetup.exe" -Algorithm SHA256).Hash.ToLower()
[IO.File]::WriteAllText("$dist\update.txt", "$ver $sha`n")
"version $ver  sha256 $sha"
if ($DryRun) { return }
$notes = @"
INK PDF $ver

Download **InkPdfSetup.exe** and run it: it installs for the current user (no administrator
rights) and lets you choose the PDF association, the shortcuts and the daily update check.
Installed copies find new releases by themselves (button "업데이트" in the toolbar).

The file is not code-signed, so Windows SmartScreen may ask for confirmation.
SHA-256: $sha
"@
& gh release create "v$ver" "$dist\InkPdfSetup.exe" "$dist\update.txt" -R $repo --target $Target --title "INK PDF $ver" --notes $notes
if ($LASTEXITCODE) { throw 'release failed' }
