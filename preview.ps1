# Builds the source as it is now and opens it, without a release: build\preview\inkpdf.exe.
# The installed program is not touched. The settings (HKCU\Software\INK PDF) are the ones of the
# installed program, so what is chosen here stays there too.
#   .\preview.ps1                 build and open
#   .\preview.ps1 file.pdf        ... and open that file
#   .\preview.ps1 -NoRun          only build
param([string]$File, [switch]$NoRun)
$ErrorActionPreference = 'Stop'
$out = Join-Path $PSScriptRoot 'build\preview'
$exe = Join-Path $out 'inkpdf.exe'
# an earlier preview of this folder is closed first (only that one: by its path)
Get-Process inkpdf -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | ForEach-Object { $_.CloseMainWindow() | Out-Null; if (-not $_.WaitForExit(3000)) { $_.Kill() } }
& (Join-Path $PSScriptRoot 'build.ps1') -OutDir $out
if ($NoRun) { return }
if ($File) { Start-Process $exe -ArgumentList ('"{0}"' -f (Resolve-Path $File)) } else { Start-Process $exe }
'opened: ' + $exe
