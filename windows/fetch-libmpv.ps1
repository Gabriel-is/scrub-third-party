# Downloads libmpv for Windows into vendor\mpv: the mpv project's own LGPL
# build (libmpv-<version>-x86_64-w64-mingw32-lgpl.zip on
# https://github.com/mpv-player/mpv/releases), pinned by version and SHA-256.
#
# Why this build: scrub is closed source, so it may only ship an LGPL libmpv
# (mpv built with -Dgpl=false, FFmpeg without --enable-gpl). mpv's release
# builds are made by mpv's CI from its public build scripts (ci/ in the mpv
# source), on top of the BtbN/FFmpeg-Builds LGPL toolchain. The earlier
# source, zhongfly/mpv-winbuild, is a GPL build (x264, x265...). The DLL stays a
# separate file next to scrub.exe, so users can swap in their own build.
#
# To update: change $Version and $Sha256 (download the zip, check its .asc
# signature against mpv's release key, then `Get-FileHash`), and update
# docs/licenses.md.
#
# Usage: scriptsetch-libmpv.ps1 [-Dest <folder>]   (default: vendor\mpv of this checkout)
param([string]$Dest = "")
$ErrorActionPreference = "Stop"
$Version = "0.42.0"
$Sha256 = "8e5f77430efc53ef175804ba6618527e3af0448a0dcabf04d3cc72659d1a6fce"

$root = Split-Path $PSScriptRoot -Parent
$dest = if ($Dest) { $Dest } else { Join-Path $root "vendor\mpv" }
New-Item -ItemType Directory -Force $dest | Out-Null

$name = "libmpv-v$Version-x86_64-w64-mingw32-lgpl.zip"
$url = "https://github.com/mpv-player/mpv/releases/download/v$Version/$name"
$archive = Join-Path $dest $name
Write-Host "Downloading $name..."
Invoke-WebRequest $url -OutFile $archive
$got = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLower()
if ($got -ne $Sha256) {
    Remove-Item $archive
    throw "checksum mismatch for $name (got $got, want $Sha256)"
}
# Only what scrub uses: the DLL, its import library, headers and licence.
# (The libbluray Java files are for Blu-ray menus, which scrub doesn't offer.)
$tmp = Join-Path $dest "unpack"
if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
Expand-Archive $archive -DestinationPath $tmp
Copy-Item (Join-Path $tmp "libmpv-2.dll"), (Join-Path $tmp "libmpv.dll.a"), (Join-Path $tmp "LICENSE.LGPL") $dest -Force
Copy-Item (Join-Path $tmp "include") $dest -Recurse -Force
Remove-Item -Recurse -Force $tmp
Remove-Item $archive
Set-Content (Join-Path $dest "VERSION.txt") "mpv $Version, official LGPL build ($name, sha256 $Sha256)"

& (Join-Path $PSScriptRoot "check-lgpl.ps1") (Join-Path $dest "libmpv-2.dll")
Write-Host "libmpv ready: $(Join-Path $dest 'libmpv-2.dll')"
