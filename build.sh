#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$root/common.sh"
source "$root/version.env"
version="$WINE_VERSION"
work="$root/build"
source_dir="$work/wine-$version"

download() {
  local url="$1" file="$2" expected="$3"
  if [[ ! -f "$file" ]]; then
    curl --fail --location --retry 3 "$url" -o "$file.part"
    mv "$file.part" "$file"
  fi
  if [[ "$(sha256 "$file")" != "$expected" ]]; then
    echo "Checksum mismatch: $file" >&2
    exit 1
  fi
}

mkdir -p "$work"
download "$(source_url "$version")" "$work/wine-$version.tar.xz" "$WINE_SHA256"
if [[ ! -f "$source_dir/.patched" ]]; then
  rm -rf "$source_dir" "$work/obj"
  tar -xJf "$work/wine-$version.tar.xz" -C "$work"
  apply_patches "$source_dir"
  touch "$source_dir/.patched"
fi

options=(--prefix=/wine --enable-archs=i386,x86_64 --disable-tests --with-freetype --with-gnutls
  --without-capi --without-cups --without-ffmpeg --without-gphoto --without-gssapi --without-gstreamer
  --without-krb5 --without-netapi --without-pcap --without-sane --without-sdl --without-usb
  --without-v4l2 --without-vulkan)

case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) mamba_platform=osx-arm64 mamba_hash=488515013ecdeb3756bb81439a58d612866abecd0b3f3bbbc69de5e31a04efff
    target_platform=osx-64 ;;
  Darwin-x86_64) mamba_platform=osx-64 mamba_hash=0d6a447ffb45a422089b10da0ee284a975e3c511e8445d561ce527626c542324
    target_platform=osx-64 ;;
  Linux-x86_64) mamba_platform=linux-64 mamba_hash=73ffc9f5294c552c6abf3c647a014e3076a19e6dccd01286302e923a1cba9d1d
    target_platform=linux-64 ;;
  *)
    echo "Unsupported host: $(uname -s) $(uname -m)" >&2
    exit 1
    ;;
esac
download "https://github.com/mamba-org/micromamba-releases/releases/download/2.10.0-1/micromamba-$mamba_platform" \
  "$work/micromamba" "$mamba_hash"
chmod +x "$work/micromamba"
create_environment() {
  local prefix="$work/$1"
  shift
  if [[ ! -f "$prefix/.ready" ]]; then
    rm -rf "$prefix"
    MAMBA_ROOT_PREFIX="$work/mamba" "$work/micromamba" create --yes --platform "$target_platform" \
      --prefix "$prefix" --override-channels --channel conda-forge "$@"
    touch "$prefix/.ready"
  fi
}
# Both platforms compile Wine's Windows side with the same compiler.
# Without llvm-tools, Wine falls back to the host's GNU dlltool and lld rejects the import libraries.
pe_compiler=(clang=23.1.7 lld=23.1.7 llvm-tools=23.1.7)

case "$(uname -s)" in
  Darwin)
    platform=macos
    # The runtime libraries are bundled with Wine, so they live apart from the build tools.
    create_environment runtime freetype=2.15.0 gnutls=3.8.13 zstd=1.6.0
    create_environment tools bison=3.8.2 flex=2.6.4 make pkg-config=0.29.2 "${pe_compiler[@]}"

    export PATH="$work/tools/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    export CC="/usr/bin/clang -arch x86_64" CXX="/usr/bin/clang++ -arch x86_64"
    export PKG_CONFIG_LIBDIR="$work/runtime/lib/pkgconfig"
    export LDFLAGS="-Wl,-rpath,@loader_path/../../"
    export MACOSX_DEPLOYMENT_TARGET=13.0
    options+=(--without-x --with-mingw="$work/tools/bin/clang")
    run=(arch -x86_64)
    ;;
  Linux)
    platform=linux
    create_environment tools "${pe_compiler[@]}"
    options+=(--with-mingw="$work/tools/bin/clang" --with-x --without-wayland)
    run=()
    ;;
esac

export CFLAGS="-O2" CROSSCFLAGS="-O2"
mkdir -p "$work/obj" "$work/dist"
# Build tools such as sfnt2fon run from the build tree, where the rpath resolves to $work/obj.
if [[ "$platform" == macos ]]; then
  ln -sf "$work/runtime/lib/"*.dylib "$work/obj/"
fi
cd "$work/obj"
if [[ ! -f Makefile ]]; then
  ${run[@]+"${run[@]}"} /bin/sh "$source_dir/configure" "${options[@]}"
fi
${run[@]+"${run[@]}"} make -j"$(getconf _NPROCESSORS_ONLN)"
rm -rf "$work/stage"
${run[@]+"${run[@]}"} make install-lib DESTDIR="$work/stage"
if [[ "$platform" == macos ]]; then
  cp -R "$work/runtime/lib/"*.dylib "$work/stage/wine/lib/"
fi
cp "$source_dir/COPYING.LIB" "$work/stage/wine/"

archive="$work/dist/wine-$version-ffnx-$platform-x86_64.tar.xz"
tar -cJf "$archive" -C "$work/stage" wine
echo "Created $archive"
