#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: ./bump.sh <Wine version, for example 12.0-rc4>" >&2
  exit 1
fi
version="$1"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$root/common.sh"

temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT
archive="$temporary/wine-$version.tar.xz"
curl --fail --location --retry 3 "$(source_url "$version")" -o "$archive"
tar -xJf "$archive" -C "$temporary"
if ! apply_patches "$temporary/wine-$version"; then
  echo "The patches do not apply to Wine $version. Update them before bumping." >&2
  exit 1
fi

cat > "$root/version.env" <<EOF
WINE_VERSION=$version
WINE_SHA256=$(sha256 "$archive")
# Increase to release the same Wine version again, for example after changing a patch.
REVISION=1
EOF
echo "Updated version.env to Wine $version. Commit and push it to build and release."
