#!/usr/bin/env bash
# Builds scrub's macOS media stack from pinned upstream sources, LGPL only:
#   <prefix>/bin/ffmpeg, ffprobe           FFmpeg, configured WITHOUT --enable-gpl
#                                          or --enable-nonfree (LGPL 2.1+)
#   <prefix>/lib/libav*.dylib, libsw*.dylib  FFmpeg's libraries (shared, @rpath)
#   <prefix>/lib/libmpv.2.dylib            mpv built with -Dgpl=false (LGPL 2.1+),
#                                          linked to the FFmpeg dylibs above
#   <prefix>/share/scrub-media/            licence texts, the source tarballs'
#                                          names and checksums, this script
#
# Usage: scripts/build-media-mac.sh <arm64|x86_64> [prefix]
#   Default prefix: ~/ci-cache/scrub-media/<pin hash>-<arch>. A finished prefix
#   (it has .done) is reused, so CI only builds when a pin below changes.
#   x86_64 is cross-compiled from Apple Silicon (clang -arch x86_64): no
#   Rosetta or MacPorts needed.
#
# Why build it: Homebrew's and MacPorts' mpv and ffmpeg are GPL builds
# (x264, x265, rubberband...), and scrub is closed source, so it may only ship
# LGPL builds of them, as separate, swappable dylibs (users can relink scrub
# with their own build: replace Contents/Frameworks/libmpv.2.dylib or the
# libav*.dylib files). mpv's own deps are linked statically into libmpv; all
# of them are permissive or LGPL (see docs/licenses.md).
#
# Needs: Xcode command line tools, python3, cmake, git, curl. meson and ninja
# come from PyPI into a private venv; nasm is built from source.
# Every download is checked against the SHA-256 pinned here.
set -euo pipefail

arch="${1:?usage: build-media-mac.sh <arm64|x86_64> [prefix]}"
case "$arch" in arm64 | x86_64) ;; *) echo "unknown arch $arch"; exit 1 ;; esac
export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-15.0}"
jobs="${SCRUB_MEDIA_JOBS:-4}"
here="$(cd "$(dirname "$0")" && pwd)"

# ---------------------------------------------------------------- pins
# name version url sha256
PINS="
ffmpeg   9.0.3   https://ffmpeg.org/releases/ffmpeg-9.0.3.tar.xz ca9648b3add91f598ae8fecdddc18d8e58adc210efff22fd14a3ed39664aa7da
mpv      0.42.0  https://github.com/mpv-player/mpv/archive/refs/tags/v0.42.0.tar.gz bcfebbfa2b65a6d88dc97ea18117831072373e38b5785a2afb874ed4df5070dd
nasm     2.16.03 https://www.nasm.us/pub/nasm/releasebuilds/2.16.03/nasm-2.16.03.tar.xz 1412a1c760bbd05db026b6c0d1657affd6631cd0a63cddb6f73cc6d4aa616148
dav1d    1.5.5   https://downloads.videolan.org/pub/videolan/dav1d/1.5.5/dav1d-1.5.5.tar.xz ca96b1d0ba3f01f55de7231d775892b64994ba061aaeeaaa4f662a390b3abf9e
freetype 2.15.0  https://download.savannah.gnu.org/releases/freetype/freetype-2.15.0.tar.xz 93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5
fribidi  1.0.18  https://github.com/fribidi/fribidi/releases/download/v1.0.18/fribidi-1.0.18.tar.xz 1de5e8073d035388b71d0b2d452b1da1f8caeea8a7702997b401fe1b6250727f
harfbuzz 15.2.0  https://github.com/harfbuzz/harfbuzz/releases/download/15.2.0/harfbuzz-15.2.0.tar.xz e2ec49090744383cdbe7df808c1cedaafba06a97be8dc4211fe546ba585f12cb
libass   0.17.5  https://github.com/libass/libass/releases/download/0.17.5/libass-0.17.5.tar.xz 2dca25c0e0c837ddf00b52011b3f82cac1e4ddd3ad018227806b0c2288864acc
uchardet 0.0.8   https://www.freedesktop.org/software/uchardet/releases/uchardet-0.0.8.tar.xz e97a60cfc00a1c147a674b097bb1422abd9fa78a2d9ce3f3fdcc2e78a34ac5f0
lua      5.1.5   https://www.lua.org/ftp/lua-5.1.5.tar.gz 2640fc56a795f29d28ef15e13c34a47e223960b0240e8cb0a82d9b0738695333
"
# libplacebo needs its git submodules (glad, jinja, fast_float), so it comes
# from git at a pinned commit (tag v7.387.0).
PLACEBO_REPO="https://code.videolan.org/videolan/libplacebo.git"
PLACEBO_TAG="v7.387.0"
PLACEBO_COMMIT="275f7dea27924cdd34ab2e6c20e448b6bc4fab65"
MESON_VERSION="1.9.1"
NINJA_VERSION="1.13.0"

# The cache key: the pins and this script's commands (not its comments).
pin_hash="$( { echo "$PINS" "$PLACEBO_COMMIT" "$MESON_VERSION" "$MACOSX_DEPLOYMENT_TARGET"; grep -v '^[[:space:]]*#' "$0"; } | shasum -a 256 | cut -c1-12)"
if [ "${2:-}" = "--print-prefix" ]; then
  echo "$HOME/ci-cache/scrub-media/$pin_hash-$arch"
  exit 0
fi
prefix="${2:-$HOME/ci-cache/scrub-media/$pin_hash-$arch}"
if [ -e "$prefix/.done" ]; then
  echo "media stack already built: $prefix"
  exit 0
fi
work="${SCRUB_MEDIA_WORK:-$HOME/ci-cache/scrub-media/work-$pin_hash-$arch}"
src="$HOME/ci-cache/scrub-media/src"
mkdir -p "$prefix" "$work" "$src"
log="$work/build.log"
echo "== building the LGPL media stack ($arch) into $prefix (log: $log)"

pin() { echo "$PINS" | awk -v n="$1" '$1==n{print $'"$2"'}'; }
fetch() { # name -> path of the verified tarball
  local url sum file
  url="$(pin "$1" 3)"; sum="$(pin "$1" 4)"
  file="$src/$1-$(pin "$1" 2).${url##*.}"
  case "$url" in *.tar.gz) file="$src/$1-$(pin "$1" 2).tar.gz" ;; *.tar.xz) file="$src/$1-$(pin "$1" 2).tar.xz" ;; esac
  if [ ! -s "$file" ] || [ "$(shasum -a 256 "$file" | cut -d' ' -f1)" != "$sum" ]; then
    curl -fsSL --retry 3 -o "$file.part" "$url"
    mv "$file.part" "$file"
  fi
  [ "$(shasum -a 256 "$file" | cut -d' ' -f1)" = "$sum" ] || { echo "checksum mismatch: $1 ($url)"; exit 1; }
  echo "$file"
}
unpack() { # name -> fresh source dir in $work
  local tarball dir
  tarball="$(fetch "$1")"
  dir="$work/$1"
  rm -rf "$dir" && mkdir -p "$dir"
  tar -xf "$tarball" -C "$dir" --strip-components 1
  echo "$dir"
}

# ---------------------------------------------------------------- tools
tools="$HOME/ci-cache/scrub-media/tools"
mkdir -p "$tools"
if [ ! -x "$tools/venv/bin/meson" ] || ! "$tools/venv/bin/meson" --version | grep -qx "$MESON_VERSION"; then
  python3 -m venv "$tools/venv"
  "$tools/venv/bin/pip" -q install "meson==$MESON_VERSION" "ninja==$NINJA_VERSION"
fi
if [ ! -x "$tools/bin/nasm" ]; then
  d="$(unpack nasm)"
  (cd "$d" && ./configure --prefix="$tools" && make -j"$jobs" nasm ndisasm && mkdir -p "$tools/bin" && cp nasm ndisasm "$tools/bin/") >>"$log" 2>&1
fi
export PATH="$tools/venv/bin:$tools/bin:/usr/bin:/bin:/usr/sbin:/sbin:$(dirname "$(command -v cmake)")"

# Only our own prefix is visible to pkg-config and CMake: nothing from
# Homebrew or MacPorts may sneak into the build (their libraries are GPL or
# simply not shipped).
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"
unset PKG_CONFIG_PATH
export CMAKE_PREFIX_PATH="$prefix"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
cflags="-arch $arch -isysroot $sdk -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET -O2"
# headerpad: room for build-mac.sh (dylibbundler) to rewrite install names.
export CFLAGS="$cflags" CXXFLAGS="$cflags" OBJCFLAGS="$cflags" LDFLAGS="-arch $arch -isysroot $sdk -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET -Wl,-headerpad_max_install_names"
cpu="$([ "$arch" = arm64 ] && echo aarch64 || echo x86_64)"
cross="$work/cross.ini"
cat >"$cross" <<EOF
[binaries]
c = ['clang', '-arch', '$arch']
cpp = ['clang++', '-arch', '$arch']
objc = ['clang', '-arch', '$arch']
objcpp = ['clang++', '-arch', '$arch']
ar = 'ar'
strip = 'strip'
pkg-config = 'pkg-config'
nasm = '$tools/bin/nasm'
[properties]
pkg_config_libdir = '$prefix/lib/pkgconfig'
needs_exe_wrapper = true
[host_machine]
system = 'darwin'
subsystem = 'macos'
kernel = 'xnu'
cpu_family = '$cpu'
cpu = '$cpu'
endian = 'little'
EOF
# pkg-config itself: Homebrew's pkgconf is fine as a tool (it links nothing in).
command -v pkg-config >/dev/null || export PATH="$PATH:/opt/homebrew/bin:/opt/local/bin"
command -v pkg-config >/dev/null || { echo "missing pkg-config"; exit 1; }

mesonb() { # name srcdir [options...]: static library into $prefix
  local name="$1" dir="$2"; shift 2
  echo "-- $name"
  (cd "$dir" && meson setup build --cross-file "$cross" --prefix "$prefix" --libdir lib \
      --buildtype release --default-library static --wrap-mode nodownload -Dauto_features=disabled "$@" &&
    meson compile -C build -j "$jobs" && meson install -C build) >>"$log" 2>&1 || { tail -40 "$log"; exit 1; }
}

# ---------------------------------------------------------------- libraries
mesonb dav1d "$(unpack dav1d)" -Denable_tools=false -Denable_tests=false -Denable_asm=true
mesonb freetype "$(unpack freetype)" -Dzlib=disabled -Dpng=disabled -Dbzip2=disabled -Dbrotli=disabled -Dharfbuzz=disabled
mesonb fribidi "$(unpack fribidi)" -Ddocs=false -Dtests=false -Dbin=false
mesonb harfbuzz "$(unpack harfbuzz)" -Dfreetype=enabled -Dcoretext=enabled -Dtests=disabled -Ddocs=disabled -Dutilities=disabled
mesonb libass "$(unpack libass)" -Dcoretext=enabled -Dfontconfig=disabled -Ddirectwrite=disabled -Dasm=disabled -Dtest=disabled -Dcompare=disabled -Dprofile=disabled -Dfuzz=disabled -Dcheckasm=disabled -Dlibunibreak=disabled

echo "-- uchardet"
d="$(unpack uchardet)"
(cd "$d" && cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix" -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET" -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_BINARY=OFF -DBUILD_STATIC=ON &&
  cmake --build build -j "$jobs" && cmake --install build) >>"$log" 2>&1 || { tail -40 "$log"; exit 1; }
# uchardet is C++: anyone linking the static library needs the C++ runtime.
sed -i '' -E 's/^(Libs:.*)$/\1 -lc++/' "$prefix/lib/pkgconfig/uchardet.pc"

echo "-- lua 5.1"
d="$(unpack lua)"
(cd "$d/src" && for f in lapi lcode ldebug ldo ldump lfunc lgc llex lmem lobject lopcodes lparser lstate lstring ltable ltm lundump lvm lzio lauxlib lbaselib ldblib liolib lmathlib loslib ltablib lstrlib loadlib linit; do
    clang $cflags -DLUA_USE_MACOSX -c "$f.c" -o "$f.o" || exit 1
  done && ar rcs liblua5.1.a ./*.o && mkdir -p "$prefix/include/lua5.1" &&
  cp lua.h luaconf.h lualib.h lauxlib.h ../etc/lua.hpp "$prefix/include/lua5.1/" && cp liblua5.1.a "$prefix/lib/") >>"$log" 2>&1 || { tail -40 "$log"; exit 1; }
cat >"$prefix/lib/pkgconfig/lua5.1.pc" <<EOF
prefix=$prefix
Name: Lua
Description: Lua 5.1 (MIT)
Version: 5.1.5
Libs: -L\${prefix}/lib -llua5.1
Cflags: -I\${prefix}/include/lua5.1
EOF

echo "-- libplacebo"
pl="$work/libplacebo"
rm -rf "$pl"
git clone -q --branch "$PLACEBO_TAG" --depth 1 --recurse-submodules --shallow-submodules "$PLACEBO_REPO" "$pl" >>"$log" 2>&1
[ "$(git -C "$pl" rev-parse HEAD)" = "$PLACEBO_COMMIT" ] || { echo "libplacebo $PLACEBO_TAG is not commit $PLACEBO_COMMIT"; exit 1; }
# Keep the exact tree (with submodules) for the source offer.
tar -czf "$src/libplacebo-$PLACEBO_TAG.tar.gz" -C "$work" --exclude .git libplacebo
mesonb libplacebo "$pl" -Dopengl=enabled -Dvulkan=disabled -Dd3d11=disabled -Dglslang=disabled -Dshaderc=disabled \
  -Dlcms=disabled -Dlibdovi=disabled -Ddemos=false -Dtests=false -Dbench=false -Dfuzz=false -Dxxhash=disabled -Dunwind=disabled

# ---------------------------------------------------------------- FFmpeg (LGPL)
echo "-- ffmpeg"
d="$(unpack ffmpeg)"
ffcross=()
if [ "$arch" != "$(uname -m)" ]; then ffcross=(--enable-cross-compile --target-os=darwin); fi
(cd "$d" && ./configure --prefix="$prefix" --arch="$arch" "${ffcross[@]}" --cc="clang -arch $arch" --cxx="clang++ -arch $arch" \
    --x86asmexe="$tools/bin/nasm" --pkg-config=pkg-config \
    --extra-cflags="$cflags" --extra-ldflags="$LDFLAGS" --extra-libs=-liconv \
    --enable-shared --disable-static --install-name-dir='@rpath' \
    --disable-gpl --disable-nonfree --disable-version3 \
    --disable-autodetect --disable-doc --disable-debug --disable-ffplay \
    --enable-zlib --enable-iconv --enable-securetransport \
    --enable-videotoolbox --enable-audiotoolbox \
    --enable-libdav1d &&
  make -j"$jobs" && make install) >>"$log" 2>&1 || { tail -60 "$log"; exit 1; }
# The binaries find the libraries next to themselves or in ../lib (the
# bundle uses ../Frameworks; build-mac.sh rewrites that).
for b in ffmpeg ffprobe; do install_name_tool -add_rpath "@loader_path/../lib" "$prefix/bin/$b" 2>/dev/null || true; done

# ---------------------------------------------------------------- mpv (LGPL)
echo "-- mpv"
d="$(unpack mpv)"
# The one change to mpv's source (it's part of the source offer): mpv 0.42's
# Swift view casts to MetalLayer, a class it only compiles with Vulkan, which
# this build leaves out. Its base class CAMetalLayer has the same isOpaque.
sed -i '' 's/layer as? MetalLayer {/layer as? CAMetalLayer {/' "$d/video/out/mac/view.swift"
grep -q 'layer as? CAMetalLayer {' "$d/video/out/mac/view.swift" || { echo "mpv patch didn't apply"; exit 1; }
# FFmpeg is shared; everything else in $prefix is a static library, so it links
# in. (No --prefer-static: it would refuse the SDK's libiconv, which is a dylib.)
(cd "$d" && meson setup build --cross-file "$cross" --prefix "$prefix" --libdir lib --buildtype release \
    --default-library shared --wrap-mode nodownload -Dauto_features=disabled \
    -Dgpl=false -Dlibmpv=true -Dcplayer=false -Dtests=false -Dbuild-date=false \
    -Dlua=lua5.1 -Diconv=enabled -Duchardet=enabled -Dzlib=enabled \
    -Dcocoa=enabled -Dgl=enabled -Dgl-cocoa=enabled -Dplain-gl=enabled -Dvideotoolbox-gl=enabled \
    -Dcoreaudio=enabled -Davfoundation=enabled \
    -Dmacos-10-15-4-features=enabled -Dmacos-11-features=enabled -Dmacos-11-3-features=enabled -Dmacos-12-features=enabled \
    -Dswift-build=enabled "-Dswift-flags=-target $arch-apple-macos$MACOSX_DEPLOYMENT_TARGET" \
    -Dmacos-cocoa-cb=disabled -Dmacos-media-player=disabled -Dmacos-touchbar=disabled \
    -Djavascript=disabled -Drubberband=disabled -Dvapoursynth=disabled -Dlibbluray=disabled -Ddvdnav=disabled -Dcdda=disabled \
    -Dlibarchive=disabled -Djpeg=disabled -Dlcms2=disabled -Dzimg=disabled -Dvulkan=disabled -Dshaderc=disabled -Dspirv-cross=disabled &&
  meson compile -C build -j "$jobs" && meson install -C build) >>"$log" 2>&1 || { tail -60 "$log"; exit 1; }
install_name_tool -id "@rpath/libmpv.2.dylib" "$prefix/lib/libmpv.2.dylib"
# The libraries find each other next to themselves (build-mac.sh rewrites
# this inside the app anyway).
for f in "$prefix/lib/"*.dylib; do
  [ -L "$f" ] && continue
  otool -l "$f" | grep -q "path @loader_path " || install_name_tool -add_rpath "@loader_path" "$f"
done
# Every object must target the deployment version (swiftc picks the SDK's own
# version unless told), or the app needs a newer macOS than it says.
for f in "$prefix/lib/"*.dylib "$prefix/bin/ffmpeg" "$prefix/bin/ffprobe"; do
  [ -L "$f" ] && continue
  bad="$(otool -l "$f" | awk '/LC_BUILD_VERSION/{b=1} b&&/minos/{print $2; b=0}' | sort -uV | awk -v t="$MACOSX_DEPLOYMENT_TARGET" '{ split($1,a,"."); split(t,b,"."); if (a[1]+0 > b[1]+0 || (a[1]+0 == b[1]+0 && a[2]+0 > b[2]+0)) print }')"
  [ -z "$bad" ] || { echo "$(basename "$f") needs macOS $bad, more than $MACOSX_DEPLOYMENT_TARGET"; exit 1; }
done

# ---------------------------------------------------------------- licences + source offer
share="$prefix/share/scrub-media"
mkdir -p "$share/licenses"
cp "$work/ffmpeg/COPYING.LGPLv2.1" "$share/licenses/FFmpeg-LGPL-2.1.txt"
cp "$work/mpv/LICENSE.LGPL" "$share/licenses/mpv-LGPL-2.1.txt"
cp "$work/libass/COPYING" "$share/licenses/libass-ISC.txt"
cp "$work/libplacebo/LICENSE" "$share/licenses/libplacebo-LGPL-2.1.txt"
cp "$work/freetype/LICENSE.TXT" "$share/licenses/FreeType.txt"
cp "$work/freetype/docs/FTL.TXT" "$share/licenses/FreeType-FTL.txt"
cp "$work/fribidi/COPYING" "$share/licenses/FriBidi-LGPL-2.1.txt"
cp "$work/harfbuzz/COPYING" "$share/licenses/HarfBuzz-MIT.txt"
cp "$work/dav1d/COPYING" "$share/licenses/dav1d-BSD-2.txt"
cp "$work/uchardet/COPYING" "$share/licenses/uchardet-MPL-1.1.txt"
cp "$work/lua/COPYRIGHT" "$share/licenses/Lua-MIT.txt"
cp "$0" "$share/build-media-mac.sh"
{
  echo "scrub media stack ($arch, macOS $MACOSX_DEPLOYMENT_TARGET+), built by build-media-mac.sh from:"
  echo "$PINS" | awk 'NF{printf "  %-9s %-8s %s\n           sha256 %s\n", $1, $2, $3, $4}'
  echo "  libplacebo $PLACEBO_TAG $PLACEBO_REPO (commit $PLACEBO_COMMIT)"
} >"$share/SOURCES.txt"
"$prefix/bin/ffmpeg" -hide_banner -version >"$share/ffmpeg-version.txt" 2>&1 || true

"$here/check-lgpl.sh" "$prefix/bin/ffmpeg" "$prefix/lib/libmpv.2.dylib"
touch "$prefix/.done"
echo "== done: $prefix"
