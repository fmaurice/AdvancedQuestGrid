#!/usr/bin/env bash
# Builds an installable zip: dist/AdvancedQuestGrid-<version>.zip
# Usage: scripts/build.sh [version]   (defaults to the latest git tag, or "dev")
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-$(git -C "$ROOT" describe --tags --abbrev=0 2>/dev/null || echo dev)}"
NAME=AdvancedQuestGrid
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

mkdir -p "$STAGE/$NAME" "$ROOT/dist"
mkdir -p "$STAGE/$NAME/media"
cp "$ROOT"/*.lua "$ROOT/$NAME.toc" "$ROOT/LICENSE" "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$STAGE/$NAME/"
cp "$ROOT/media/icon.tga" "$STAGE/$NAME/media/"
sed -i "s/@project-version@/$VERSION/" "$STAGE/$NAME/$NAME.toc"

OUT="$ROOT/dist/$NAME-$VERSION.zip"
rm -f "$OUT"
(cd "$STAGE" && zip -qr "$OUT" "$NAME")
echo "$OUT"
