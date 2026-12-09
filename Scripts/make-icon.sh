#!/bin/bash
# Draws the app icon and writes Scripts/icon/AppIcon.icns (docs/system/app.md, "The app icon"),
# which Scripts/make-app.sh copies into the bundle. Run it after changing
# Scripts/icon/draw-icon.swift and commit both. Uses only the system's swift and iconutil.
#
# Usage: Scripts/make-icon.sh
set -euo pipefail

ICON_DIR="$(cd "$(dirname "$0")/icon" && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/make-icon.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
swift "$ICON_DIR/draw-icon.swift" "$WORK/AppIcon.iconset"
iconutil -c icns "$WORK/AppIcon.iconset" -o "$ICON_DIR/AppIcon.icns"
echo "wrote $ICON_DIR/AppIcon.icns"
