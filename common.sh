# Shared by build.sh and bump.sh.

source_url() {
  local version="$1" series minor
  minor="${version#*.}"
  if [[ "${minor%%[.-]*}" == 0 ]]; then series="${version%%.*}.0"; else series="${version%%.*}.x"; fi
  echo "https://dl.winehq.org/wine/source/$series/wine-$version.tar.xz"
}

sha256() {
  local output
  if command -v sha256sum >/dev/null; then output="$(sha256sum "$1")"; else output="$(shasum -a 256 "$1")"; fi
  echo "${output%% *}"
}

apply_patches() {
  local patch_file
  for patch_file in "$root"/patches/*.patch; do
    patch -d "$1" -p1 < "$patch_file"
  done
}
