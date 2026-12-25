#!/bin/sh
# Installs the version of Blood that package.blood asks for. The installer is pinned here, and checks
# the download against the checksums published with that release.
set -eu
VERSION=$(sed -n 's/.*toolchain: "\(.*\)".*/\1/p' package.blood)
COMMIT=37743b769c9addf5c6ed0357caede6d6e8979992
SHA256=56f2d69efbca86a911f67daf073b426152a68a7cae29757f5aa83f20b8008a10
T=$(mktemp -d)
curl -fsSL --retry 3 -o "$T/install.sh" "https://raw.githubusercontent.com/anomalyco/blood/$COMMIT/tools/install/install.sh"
echo "$SHA256  $T/install.sh" | shasum -a 256 -c -
sh "$T/install.sh" --version "$VERSION"
if [ -n "${GITHUB_PATH:-}" ]; then echo "$HOME/.blood/bin" >> "$GITHUB_PATH"; fi
