# Builds build\inkpdf.exe.
# Needs only a Rust toolchain for x86_64-pc-windows-gnu: rustc is used as the
# driver of its built-in LLVM assembler, and its bundled lld as the linker.
param([string]$OutDir)   # default: build\
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$out = if ($OutDir) { $OutDir } else { Join-Path $root 'build' }
New-Item -ItemType Directory -Force $out | Out-Null

$target = 'x86_64-pc-windows-gnu'
$sysroot = (& rustc --print sysroot).Trim()
$link = Join-Path $sysroot "lib\rustlib\$target\bin\gcc-ld\lld-link.exe"
if (-not (Test-Path $link)) { throw "lld-link not found: $link (rustup toolchain install stable-$target)" }

& rustc --edition 2021 --target $target --crate-type lib --emit=obj -C panic=abort -C debuginfo=0 -A bad_asm_style -o "$out\inkpdf.o" "$root\src\shim.rs"
if ($LASTEXITCODE) { throw 'assembling failed' }

# import libraries, generated from plain export lists
$libs = @()
foreach ($line in Get-Content "$root\src\imports.txt") {
    if ($line -notmatch '^\s*([\w.]+):\s*(.+)$') { continue }
    $dll = $Matches[1]; $names = $Matches[2] -split '\s+' | Where-Object { $_ }
    $def = "$out\$dll.def"; $lib = "$out\$dll.lib"
    "LIBRARY $dll`nEXPORTS`n" + ($names -join "`n") | Out-File -Encoding ascii $def
    & $link -lib "-def:$def" -machine:x64 "-out:$lib"
    if ($LASTEXITCODE) { throw "import library for $dll failed" }
    $libs += $lib
}

& $link -entry:start -subsystem:windows -nodefaultlib -opt:ref -debug:none "-map:$out\inkpdf.map" `
    -dynamicbase -highentropyva -nxcompat "-out:$out\inkpdf.exe" "$out\inkpdf.o" $libs
if ($LASTEXITCODE) { throw 'linking failed' }
'{0}  {1:N0} bytes' -f "$out\inkpdf.exe", (Get-Item "$out\inkpdf.exe").Length
