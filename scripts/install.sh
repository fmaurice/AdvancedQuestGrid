#!/usr/bin/env bash
# Installs the working copy into a WoW AddOns folder (replaces the installed version).
# Usage: scripts/install.sh [path/to/Interface/AddOns]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NAME=AdvancedQuestGrid
DEST="${1:-$HOME/Games/bnet/pfx/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns}"
[ -d "$DEST" ] || { echo "AddOns folder not found: $DEST (pass it as an argument)"; exit 1; }
rm -rf "${DEST:?}/$NAME"
mkdir -p "$DEST/$NAME/media"
cp "$ROOT"/*.lua "$ROOT/$NAME.toc" "$DEST/$NAME/"
cp "$ROOT/media/icon.tga" "$DEST/$NAME/media/"
sed -i "s/@project-version@/dev/" "$DEST/$NAME/$NAME.toc"
echo "Installed to $DEST/$NAME. Type /reload in game."
