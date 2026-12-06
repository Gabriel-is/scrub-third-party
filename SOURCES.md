# Sources

Exact source archives behind the binaries scrub ships. Each archive is also
attached to the matching [release](../../releases), and its SHA-256 is listed
here.

## Release `media-2026.12` (scrub with mpv 0.42.0)

### Binaries in the release

| File | What | SHA-256 |
|---|---|---|
| scrub-media-mac-arm64.tar.gz | macOS Apple Silicon: libmpv, FFmpeg dylibs, ffmpeg, ffprobe, mpv headers, licences, SOURCES.txt (build-media-mac.sh, cache key 9509bb6be5dc) | c70cb081a1ac8c1a59bfe4a7e7d84995915b72303c7e3bbbb2166bef08b40de2 |
| scrub-media-mac-x86_64.tar.gz | macOS Intel: the same | 5f8f373acd240b2bcdcfd3ea187be2d2c8a3f09e17008b4243c4dfc4f786b04c |
| libmpv-v0.42.0-x86_64-w64-mingw32-lgpl.zip | Windows: mpv's official LGPL libmpv, unchanged | 8e5f77430efc53ef175804ba6618527e3af0448a0dcabf04d3cc72659d1a6fce |

### macOS (arm64 and x86_64), built by `mac/build-media-mac.sh`

| Component | Licence | Archive | SHA-256 | Upstream |
|---|---|---|---|---|
| FFmpeg 9.0.3 | LGPL 2.1+ (built with `--disable-gpl --disable-nonfree --disable-version3`) | ffmpeg-9.0.3.tar.xz | ca9648b3add91f598ae8fecdddc18d8e58adc210efff22fd14a3ed39664aa7da | https://ffmpeg.org/releases/ |
| mpv 0.42.0 (libmpv) | LGPL 2.1+ (`-Dgpl=false`) | mpv-0.42.0.tar.gz | bcfebbfa2b65a6d88dc97ea18117831072373e38b5785a2afb874ed4df5070dd | https://github.com/mpv-player/mpv |
| libplacebo v7.387.0 | LGPL 2.1+ | libplacebo-v7.387.0.tar.gz (git tag with submodules, commit 275f7dea27924cdd34ab2e6c20e448b6bc4fab65) | e632ff3676209fdd727e35e5f6f352dd439ff5d6aba3c6584fcbbee39d595efe | https://code.videolan.org/videolan/libplacebo |
| FriBidi 1.0.18 | LGPL 2.1+ | fribidi-1.0.18.tar.xz | 1de5e8073d035388b71d0b2d452b1da1f8caeea8a7702997b401fe1b6250727f | https://github.com/fribidi/fribidi |
| libass 0.17.5 | ISC | libass-0.17.5.tar.xz | 2dca25c0e0c837ddf00b52011b3f82cac1e4ddd3ad018227806b0c2288864acc | https://github.com/libass/libass |
| HarfBuzz 15.2.0 | MIT | harfbuzz-15.2.0.tar.xz | e2ec49090744383cdbe7df808c1cedaafba06a97be8dc4211fe546ba585f12cb | https://github.com/harfbuzz/harfbuzz |
| FreeType 2.15.0 | FreeType License | freetype-2.15.0.tar.xz | 93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5 | https://freetype.org |
| dav1d 1.5.5 | BSD 2-clause | dav1d-1.5.5.tar.xz | ca96b1d0ba3f01f55de7231d775892b64994ba061aaeeaaa4f662a390b3abf9e | https://code.videolan.org/videolan/dav1d |
| uchardet 0.0.8 | MPL 1.1 | uchardet-0.0.8.tar.xz | e97a60cfc00a1c147a674b097bb1422abd9fa78a2d9ce3f3fdcc2e78a34ac5f0 | https://www.freedesktop.org/wiki/Software/uchardet/ |
| Lua 5.1.5 | MIT | lua-5.1.5.tar.gz | 2640fc56a795f29d28ef15e13c34a47e223960b0240e8cb0a82d9b0738695333 | https://www.lua.org |
| NASM 2.16.03 (build tool only) | BSD 2-clause | nasm-2.16.03.tar.xz | 1412a1c760bbd05db026b6c0d1657affd6631cd0a63cddb6f73cc6d4aa616148 | https://www.nasm.us |

meson 1.9.1 and ninja 1.13.0 come from PyPI; Apple's SDK supplies zlib,
libiconv, VideoToolbox, AudioToolbox and the Swift toolchain.

### Windows (x86_64)

| Component | Licence | Archive | SHA-256 | Upstream |
|---|---|---|---|---|
| libmpv 0.42.0, official LGPL build | LGPL 2.1+ (`-Dgpl=false`) | libmpv-v0.42.0-x86_64-w64-mingw32-lgpl.zip (binary) | 8e5f77430efc53ef175804ba6618527e3af0448a0dcabf04d3cc72659d1a6fce | https://github.com/mpv-player/mpv/releases/tag/v0.42.0 |
| mpv 0.42.0 source | LGPL 2.1+ | mpv-0.42.0.tar.gz | bcfebbfa2b65a6d88dc97ea18117831072373e38b5785a2afb874ed4df5070dd | https://github.com/mpv-player/mpv |
| FFmpeg git baa68e6 (inside the DLL) | LGPL 3+ | ffmpeg-git-baa68e6.tar.gz (commit baa68e68b34e2de912eb7e94342cebd2545f05ed) | a533cd8e097f2c65e8ebf523ab567817a79ecc9399c5bc5405be0aaf5b79a1f1 | https://github.com/FFmpeg/FFmpeg |

The rest of the Windows DLL (libplacebo, libass, FriBidi, HarfBuzz,
FreeType, libbluray, libiconv, LuaJIT, mujs, zimg, Little CMS, libarchive,
libcurl, shaderc, glslang, SPIRV-Cross, the Vulkan loader, dav1d, libvpx,
libwebp, Opus, libvorbis, SVT-AV1, libjxl, zlib and others) is built by
mpv's CI with the BtbN/FFmpeg-Builds LGPL scripts; each library's source and
version is in https://github.com/BtbN/FFmpeg-Builds/tree/master/scripts.d.
Ask (see the README) if you need any of those archives from us.
