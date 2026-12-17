#!/usr/bin/env bash

set -euo pipefail

readonly REPO="https://github.com/gradle/gradle-completion"

# Only stable tags (vX.Y.Z), no release candidates
tag=$(git ls-remote --tags --refs "$REPO" | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+(\.[0-9]+)+$' | sort -V | tail -n 1)

readonly TARGET="$(dirname "$0")/../functions/gradle-completion-${tag#v}"

rm -rf "$TARGET"
git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$tag" "$REPO" "$TARGET"
echo "[INFO] Installed gradle-completion $tag"
