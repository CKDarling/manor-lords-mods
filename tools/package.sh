#!/usr/bin/env bash
# Build a Nexus-ready zip for one mod: dist/<Mod>-<version>-ML<game>.zip
#
#   tools/package.sh RetinueStyler            # game version defaults to 0.8.117
#   tools/package.sh RetinueStyler 0.8.120
#
# The zip's top-level folder is the mod folder, which is what both Vortex's
# Manor Lords extension (a .lua file plus a Scripts folder means "UE4SS
# script mod") and manual installs into ue4ss\Mods expect. Player data such as
# presets is never included.
set -euo pipefail

cd "$(dirname "$0")/.."

MOD="${1:?usage: tools/package.sh <ModFolder> [game-version]}"
GAME="${2:-0.8.117}"

[ -d "$MOD/Scripts" ] || { echo "error: $MOD/Scripts not found" >&2; exit 1; }
[ -f "$MOD/VERSION" ] || { echo "error: $MOD/VERSION not found" >&2; exit 1; }
[ -f "$MOD/enabled.txt" ] || { echo "error: $MOD/enabled.txt not found" >&2; exit 1; }

VERSION="$(tr -d '[:space:]' < "$MOD/VERSION")"

# If the code declares a version (M.VERSION = "x.y.z"), it must match VERSION.
CODE_VERSION="$(grep -hoE 'M\.VERSION = "[^"]+"' "$MOD"/Scripts/*.lua | head -1 | sed -E 's/.*"([^"]+)"/\1/' || true)"
if [ -n "$CODE_VERSION" ] && [ "$CODE_VERSION" != "$VERSION" ]; then
    echo "error: $MOD/VERSION is $VERSION but the code says $CODE_VERSION" >&2
    exit 1
fi

mkdir -p dist
OUT="dist/$MOD-$VERSION-ML$GAME.zip"
rm -f "$OUT"

zip -rqX "$OUT" "$MOD" \
    -x "$MOD/presets.lua*" \
    -x "$MOD/dev.txt" \
    -x "*.DS_Store" \
    -x "*/.*"

echo "built $OUT"
unzip -l "$OUT"
