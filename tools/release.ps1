# Builds the program and publishes it as a GitHub release that the update check finds:
#   InkPdfSetup.exe  the program itself (run under this name it installs itself)
#   update.txt       "version sha256" of InkPdfSetup.exe
# usage: tools\release.ps1 [-Target branch] [-DryRun]
param([string]$Target = 'main', [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$repo = 'O-DG/ink_pdf_viewer'
$m = Select-String -Path "$root\src\version.s" -Pattern '\.ascii "(\d+\.\d+\.\d+)"'
if (-not $m) { throw 'version not found in src\version.s' }
$ver = $m.Matches[0].Groups[1].Value

& "$root\build.ps1"
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
Copy-Item "$root\build\inkpdf.exe" "$dist\InkPdfSetup.exe" -Force
$sha = (Get-FileHash "$dist\InkPdfSetup.exe" -Algorithm SHA256).Hash.ToLower()
[IO.File]::WriteAllText("$dist\update.txt", "$ver $sha`n")
"version $ver  sha256 $sha"
if ($DryRun) { return }

$tags = & gh release list -R $repo --json tagName -q '.[].tagName'
if ($LASTEXITCODE) { throw 'gh cannot list the releases' }
if ($tags -contains "v$ver") { throw "release v$ver already exists: raise the version in src\version.s" }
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
