# Fails unless every media binary given is an LGPL build (the Windows twin of
# check-lgpl.sh; see there for why). Files or folders:
#   ffmpeg.exe / ffprobe.exe   -version must not show --enable-gpl / --enable-nonfree
#   libmpv*.dll                must contain "-Dgpl=false" (mpv compiles its
#                              build configuration in)
#   av*.dll / sw*.dll          must say "license: LGPL"
#   any DLL or EXE             no GPL or nonfree FFmpeg compiled in, and no
#                              GPL-only library (x264, x265, rubberband...)
param([Parameter(Mandatory, ValueFromRemainingArguments)][string[]]$Paths)
$ErrorActionPreference = "Stop"
$gplNames = '^(lib)?(x264|x265|xvidcore|rubberband|postproc|dvdnav|dvdread|cdio|davs2|xavs2|vidstab|fdk-aac)[-.0-9]*\.dll$'
$script:bad = @()

function Test-Contains([string]$file, [string]$text) {
    # Latin-1 maps every byte to one char, so a plain substring search works on binaries.
    $bytes = [System.IO.File]::ReadAllBytes($file)
    return [System.Text.Encoding]::GetEncoding(28591).GetString($bytes).Contains($text)
}

function Test-File([string]$f) {
    $name = Split-Path $f -Leaf
    if ($name -match $gplNames) { $script:bad += "$f is a GPL-only library"; return }
    if ($name -in @("ffmpeg.exe", "ffprobe.exe")) {
        $v = & $f -hide_banner -version 2>&1 | Out-String
        if ($v -match "--enable-gpl") { $script:bad += "$f was configured with --enable-gpl" }
        if ($v -match "--enable-nonfree") { $script:bad += "$f was configured with --enable-nonfree" }
    }
    if ($name -like "libmpv*.dll" -and -not (Test-Contains $f "-Dgpl=false")) { $script:bad += "$f wasn't built with -Dgpl=false" }
    if (($name -like "av*.dll" -or $name -like "sw*.dll") -and -not (Test-Contains $f "license: LGPL")) { $script:bad += "$f doesn't say it's LGPL" }
    if ((Test-Contains $f "license: GPL version") -or (Test-Contains $f "license: nonfree")) { $script:bad += "$f contains a GPL or nonfree FFmpeg" }
}

foreach ($p in $Paths) {
    if (Test-Path $p -PathType Container) {
        Get-ChildItem $p -Recurse -File -Include *.dll, *.exe | ForEach-Object { Test-File $_.FullName }
    } elseif (Test-Path $p -PathType Leaf) {
        Test-File (Resolve-Path $p).Path
    } else {
        $script:bad += "$p doesn't exist"
    }
}
if ($script:bad.Count) {
    $script:bad | ForEach-Object { Write-Host "NOT LGPL: $_" -ForegroundColor Red }
    throw "LGPL check failed"
}
Write-Host "LGPL check passed: $($Paths -join ', ')"
