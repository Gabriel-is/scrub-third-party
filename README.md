# scrub-third-party

The free software that comes with [scrub](https://scrub.tobe.you), the video
player, with its source code. This repository holds no scrub code.

scrub itself is closed source. It plays video through **mpv** (libmpv) and
**FFmpeg**, which are licensed under the GNU Lesser General Public License
(LGPL). scrub ships them as separate, replaceable libraries built without
any GPL or nonfree parts. You may swap in your own build (scrub uses only
their public interfaces) and reverse-engineer scrub as far as you need to
debug such a change.

## What's here

| Path | What |
|---|---|
| [`licenses/`](licenses) | LGPL 2.1, LGPL 3.0, and GPL 3.0 (LGPL 3 adds its terms to GPL 3) |
| [`SOURCES.md`](SOURCES.md) | Every component, its version, licence, upstream link and the SHA-256 of the exact source archive |
| [`mac/build-media-mac.sh`](mac/build-media-mac.sh) | The script that builds the macOS libraries and the `ffmpeg`/`ffprobe` programs from those archives (arm64 and x86_64) |
| [`mac/check-lgpl.sh`](mac/check-lgpl.sh), [`windows/check-lgpl.ps1`](windows/check-lgpl.ps1) | The checks scrub's build runs to make sure nothing GPL or nonfree is shipped |
| [`windows/fetch-libmpv.ps1`](windows/fetch-libmpv.ps1) | How the Windows build gets its libmpv: mpv's own official LGPL release, checked against a pinned SHA-256 |
| [Releases](../../releases) | The binaries scrub ships, and the exact source archives they were built from |

## Rebuilding

**macOS** (Xcode command line tools, python3, cmake, git, curl):

    ./mac/build-media-mac.sh arm64     # or x86_64
    ./mac/check-lgpl.sh ~/ci-cache/scrub-media/<hash>-arm64

The script downloads each pinned archive (the same files as in the release),
checks its SHA-256 and builds FFmpeg as shared libraries plus libmpv with
`-Dgpl=false`. To use your build, replace
`scrub.app/Contents/Frameworks/libmpv.2.dylib` (and the `libav*`/`libsw*`
dylibs next to it), then re-sign the app ad hoc: `codesign -f -s - --deep scrub.app`.

**Windows**: scrub uses mpv's official
`libmpv-v0.42.0-x86_64-w64-mingw32-lgpl.zip`, built by mpv's CI (`ci/` in
the mpv source) with the [BtbN/FFmpeg-Builds](https://github.com/BtbN/FFmpeg-Builds)
LGPL toolchain from FFmpeg git `baa68e6`. To use your own, replace
`libmpv-2.dll` next to `scrub.exe`.

scrub on Windows doesn't ship ffmpeg; it uses the one you installed.

## Asking for source

Everything is in this repository and its releases. If something is missing
or a link has gone stale, ask through Help > Send feedback in scrub or on
https://scrub.tobe.you, and you'll get it, for at least three years after the
release that shipped it.
