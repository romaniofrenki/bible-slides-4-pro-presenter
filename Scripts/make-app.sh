#!/bin/bash
# Builds the app from the checkout this script is in and wraps it into `Bible Slides.app`
# (docs/system/app.md): the BibleSlides binary, an Info.plist, every resource bundle the build
# made (the bundled translations and the book names are in SlidesCore's) and the app icon
# (Scripts/icon/AppIcon.icns, from Scripts/make-icon.sh) in Contents/Resources, the built-in
# YouVersion key scrambled into Contents/Resources/online-keys.bin when there is one (SRC-13), and
# an ad hoc signature that `codesign --verify --deep --strict` accepts.
#
# The built-in key comes from YOUVERSION_API_KEY, else from the main checkout's gitignored
# local/youversion.key (its first line); with neither, no key file is written. It goes to
# scramble-keys on a pipe, never as an argument, and is never printed (docs/system/online-sources.md).
#
# Writes only `<OUT>/Bible Slides.app`, replacing an older one. OUT defaults to the main
# checkout's gitignored local/out/app/; a folder inside ProPresenter's folders is refused (PL-2).
#
# Usage: Scripts/make-app.sh [debug|release]      (default release; or OUT=<dir> Scripts/make-app.sh)
set -euo pipefail

CONFIG="${1:-release}"
case "$CONFIG" in
  debug | release) ;;
  *) echo "usage: Scripts/make-app.sh [debug|release]" >&2; exit 2 ;;
esac

CHECKOUT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib/propresenter-folders.sh
source "$CHECKOUT/Scripts/lib/propresenter-folders.sh"

# The main checkout: the folder of the repository's shared .git, also from a worktree.
MAIN=""
if COMMON="$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" \
    && [ "$(basename "$COMMON")" = ".git" ]; then
  MAIN="$(dirname "$COMMON")"
fi
if [ -z "${OUT:-}" ]; then
  if [ -z "$MAIN" ]; then
    echo "error: not in a git checkout of this repo; give OUT=<dir>" >&2
    exit 2
  fi
  OUT="$MAIN/local/out/app"
fi
refuse_protected "$OUT"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
echo "building BibleSlides ($CONFIG) in $CHECKOUT"
(cd "$CHECKOUT" && swift build -c "$CONFIG" --product BibleSlides >/dev/null)
BIN="$(cd "$CHECKOUT" && swift build -c "$CONFIG" --show-bin-path)"

APP="$OUT/Bible Slides.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/BibleSlides" "$APP/Contents/MacOS/BibleSlides"

# Every resource bundle beside the binary: the app finds SlidesCore's in Contents/Resources,
# where SwiftPM's Bundle.module and the core's ResourceBundle look in an app.
bundles=0
for bundle in "$BIN"/*.bundle "$BIN"/*.resources; do
  [ -e "$bundle" ] || continue
  cp -R "$bundle" "$APP/Contents/Resources/"
  bundles=$((bundles + 1))
done
if [ ! -d "$APP/Contents/Resources/BibleVersesForProPresenter_SlidesCore.bundle" ]; then
  echo "error: no BibleVersesForProPresenter_SlidesCore.bundle next to the built BibleSlides in $BIN" >&2
  exit 1
fi

# The icon, drawn and committed by Scripts/make-icon.sh; CFBundleIconFile names it.
if [ ! -s "$CHECKOUT/Scripts/icon/AppIcon.icns" ]; then
  echo "error: no Scripts/icon/AppIcon.icns; run Scripts/make-icon.sh" >&2
  exit 1
fi
cp "$CHECKOUT/Scripts/icon/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

# The built-in key (SRC-13), scrambled by scramble-keys; printf is the shell's own, so the key is
# in no process's arguments. Spaces and line breaks around it are dropped.
KEY="${YOUVERSION_API_KEY:-}"
if [ -z "$KEY" ] && [ -n "$MAIN" ] && [ -s "$MAIN/local/youversion.key" ]; then
  IFS= read -r KEY < "$MAIN/local/youversion.key" || true
fi
KEY="${KEY//[[:space:]]/}"
if [ -n "$KEY" ]; then
  (cd "$CHECKOUT" && swift build -c "$CONFIG" --product scramble-keys >/dev/null)
  printf 'youversion=%s\n' "$KEY" | "$BIN/scramble-keys" "$APP/Contents/Resources/online-keys.bin"
  keys="a built-in key"
else
  keys="no built-in key"
fi
unset KEY

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleDisplayName</key>
	<string>Bible Slides</string>
	<key>CFBundleExecutable</key>
	<string>BibleSlides</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>app.bibleslides.BibleSlides</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>Bible Slides</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>0.1.0</string>
	<key>CFBundleVersion</key>
	<string>0.1.0</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>NSDocumentsFolderUsageDescription</key>
	<string>Bible Slides reads your ProPresenter theme to measure and lay out the slides. It never changes ProPresenter's files.</string>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
</dict>
</plist>
EOF
plutil -lint -s "$APP/Contents/Info.plist"

# Extended attributes (Finder info, a download's quarantine) would fail the strict check. The
# nested bundles are signed first, then the app, inside out.
xattr -cr "$APP"
for bundle in "$APP/Contents/Resources"/*; do
  if [ -d "$bundle" ]; then codesign --force --sign - "$bundle" 2>/dev/null; fi
done
codesign --force --sign - "$APP" 2>/dev/null
codesign --verify --deep --strict "$APP"

echo "wrote $APP ($CONFIG, $bundles resource bundle(s), $keys, signed ad hoc)"
