#!/usr/bin/env bash
# Fails (exit 1) unless every media binary given is an LGPL build.
# scrub is closed source, so it may only ship LGPL builds of FFmpeg and mpv.
#
# Usage: scripts/check-lgpl.sh <file or folder>...
#   ffmpeg / ffprobe programs   `-version` must not show --enable-gpl or
#                               --enable-nonfree
#   libav*/libsw* libraries     must say "license: LGPL" (FFmpeg compiles its
#                               licence into each library: avcodec_license())
#   libmpv                      must contain "-Dgpl=false" (mpv compiles its
#                               build configuration in) and no GPL FFmpeg
#   any file                    must not be, or contain, a GPL-only library
#                               (x264, x265, xvid, rubberband, postproc...)
# A folder is checked file by file (e.g. scrub.app, or the install folder).
# Windows: the same checks are in check-lgpl.ps1.
set -uo pipefail

fail=0
bad() { echo "NOT LGPL: $1"; fail=1; }
has() { LC_ALL=C grep -aq -- "$2" "$1"; }

# Names of GPL-only libraries; none may be shipped or linked in.
gpl_names='(lib)?(x264|x265|xvidcore|rubberband|postproc|dvdnav|dvdread|cdio|davs2|xavs2|vidstab|fdk-aac)[-.0-9]*\.(dll|dylib|so)'

check_file() {
  local f="$1" base
  base="$(basename "$f")"
  if echo "$base" | grep -Eiq "^$gpl_names$"; then bad "$f is a GPL-only library"; return; fi
  case "$base" in
    ffmpeg | ffprobe | ffmpeg.exe | ffprobe.exe)
      local v
      v="$("$f" -hide_banner -version 2>&1)" || { bad "$f doesn't run"; return; }
      echo "$v" | grep -q -- "--enable-gpl" && bad "$f was configured with --enable-gpl"
      echo "$v" | grep -q -- "--enable-nonfree" && bad "$f was configured with --enable-nonfree"
      ;;
    libmpv*.dylib | libmpv*.dll | libmpv*.so*)
      has "$f" "-Dgpl=false" || bad "$f wasn't built with -Dgpl=false"
      ;;
    libav*.dylib | libsw*.dylib | av*.dll | sw*.dll | libav*.so* | libsw*.so*)
      has "$f" "license: LGPL" || bad "$f doesn't say it's LGPL"
      ;;
    *) ;;
  esac
  # FFmpeg linked in statically (libmpv on Windows) or by another library.
  if has "$f" "license: GPL version" || has "$f" "license: nonfree"; then bad "$f contains a GPL or nonfree FFmpeg"; fi
  if LC_ALL=C grep -aEq "$gpl_names" "$f" 2>/dev/null && file "$f" 2>/dev/null | grep -q 'Mach-O'; then
    # Linked against a GPL-only dylib (otool lists dependencies by name).
    otool -L "$f" 2>/dev/null | tail -n +2 | grep -Eiq "$gpl_names" && bad "$f links a GPL-only library"
  fi
}

[ $# -gt 0 ] || { echo "usage: check-lgpl.sh <file or folder>..."; exit 2; }
for arg in "$@"; do
  if [ -d "$arg" ]; then
    while IFS= read -r -d '' f; do check_file "$f"; done < <(find "$arg" -type f \( -name 'ffmpeg' -o -name 'ffprobe' -o -name '*.exe' -o -name '*.dll' -o -name '*.dylib' -o -name '*.so*' \) -print0)
  elif [ -f "$arg" ]; then
    check_file "$arg"
  else
    bad "$arg doesn't exist"
  fi
done
if [ $fail -eq 0 ]; then echo "LGPL check passed: $*"; fi
exit $fail
