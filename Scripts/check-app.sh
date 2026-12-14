#!/bin/bash
# The check that `Bible Slides.app` builds and launches (docs/system/app.md): makes the app with
# Scripts/make-app.sh, checks that its icon holds every size, then starts it twice in its
# screenshots mode, which walks its screens, writes a picture of each and quits:
#
#   1. the binary inside the bundle, run directly: it must end with 0;
#   2. the bundle through LaunchServices, as Finder opens it (`open -n -W … --args …`).
#
# Each run must write every picture and its region file; a picture can only be written when the
# app found its resources inside the bundle (the bundled translations and the book names). The
# Translations sheet's pictures need made-up ProPresenter Bibles (`--bibles`): a test of the
# package writes them into a temporary folder (never ProPresenter's), and pictures 50 to 52 must
# name each one's row in their region file, so an empty ProPresenter section fails the run; 59
# and 59b (a chosen Bible that can't be loaded) must name the problem bar and the Export sheet's
# first item; 12f (the copyright sentence) must name `export.copyright`; 16b and 17 must name the Add button;
# 15-review-states-smallest must name `toolbar.issues` (the count still fits in the toolbar). The
# church's theme at its default path under the home folder is used when it exists, and only read:
# the app reads a copy in a temporary cache folder. Without it the pictures show the
# missing-theme states. Not run by `swift test`: a build inside a test run would wait on the
# build folder's lock.
#
# Writes into a temporary folder, removed at the end, or into OUT=<dir>, kept (the app and both
# runs' pictures). A folder inside ProPresenter's folders is refused (PL-2).
#
# Usage: Scripts/check-app.sh [debug|release]      (default release; or OUT=<dir> Scripts/check-app.sh)
set -euo pipefail

CHECKOUT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib/propresenter-folders.sh
source "$CHECKOUT/Scripts/lib/propresenter-folders.sh"

# The work folder, and a temporary folder for the run through LaunchServices (see 2. below).
if [ -n "${OUT:-}" ]; then
  refuse_protected "$OUT"
  mkdir -p "$OUT"
  WORK="$(cd "$OUT" && pwd -P)"
  KEEP=1
else
  WORK="$(mktemp -d "${TMPDIR:-/tmp}/check-app.XXXXXX")"
  KEEP=0
fi
LAUNCHED="$(mktemp -d "${TMPDIR:-/tmp}/check-app-open.XXXXXX")"
trap 'rm -rf "$LAUNCHED"; [ "$KEEP" -eq 1 ] || rm -rf "$WORK"' EXIT

OUT="$WORK" "$CHECKOUT/Scripts/make-app.sh" "$@"
APP="$WORK/Bible Slides.app"

# The icon: the file the Info.plist names is in the bundle and holds every size up to 1024.
ICON="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$APP/Contents/Info.plist")"
ICONSET="$LAUNCHED/icon.iconset"
iconutil -c iconset "$APP/Contents/Resources/$ICON.icns" -o "$ICONSET" || {
  echo "error: no readable icon $ICON.icns in $APP/Contents/Resources" >&2
  exit 1
}
for size in 16 32 128 256 512; do
  for name in "icon_${size}x${size}.png" "icon_${size}x${size}@2x.png"; do
    if [ ! -s "$ICONSET/$name" ]; then
      echo "error: the icon $ICON.icns lacks $name" >&2
      exit 1
    fi
  done
done

# The made-up Bibles, written by the package's own test into the temporary folder: the walk
# copies them into its own temporary ProPresenter folder.
BIBLES="$LAUNCHED/bibles"
(cd "$CHECKOUT" && BIBLE_SLIDES_MADE_UP_BIBLES="$BIBLES" \
    DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}" \
    swift test --filter writeTheMadeUpBiblesWhereAsked > "$WORK/bibles.log" 2>&1) || {
  echo "error: the made-up Bibles couldn't be written:" >&2
  cat "$WORK/bibles.log" >&2
  exit 1
}
for name in readable newer notes empty; do
  if [ ! -s "$BIBLES/$name.rvbible" ]; then
    echo "error: no made-up Bible $name.rvbible in $BIBLES" >&2
    exit 1
  fi
done
PICTURES=(01-paste-empty 02-paste-text 02b-paste-two-languages 02c-paste-inspector 02c-paste-inspector-smallest
          07-paste-file-refused 07-paste-file-refused-dark 03-workspace 03-workspace-dark 04-workspace-inspector
          05-nothing-planned 05-nothing-planned-dark 06-paste-no-theme 06-paste-no-theme-dark
          08-preview-one-language 08-preview-one-language-dark 09-preview-two-languages
          09-preview-two-languages-dark 58-preview-translation-name 09-preview-two-languages-inspector-smallest 10-preview-marks 10-preview-marks-dark 11-preview-large
          11-preview-large-dark
          12-export 12-export-dark 13-export-refused 13-export-refused-smallest 14-export-saved
          12f-export-copyright 12f-export-copyright-dark 12b-export-items 12c-export-failure 12d-export-replace 12e-export-many-smallest 14-export-saved-dark
          15-review-states 15-review-states-dark 15-review-states-smallest 15-review-states-dark-smallest
          15-review-states-inspector-smallest
          16-review-editing 16-review-editing-dark 17-review-empty 17-review-empty-dark
          15b-review-dense 16b-review-adding 16c-review-adding-smallest
          30-theme-built-in 30-theme-built-in-dark 31-theme-guessed 32-theme-slot-missing 32-theme-slot-missing-smallest
          31-theme-guessed-dark 32b-theme-not-a-theme 32c-theme-dense-smallest 32c-theme-dense-dark-smallest
          32d-theme-name 32e-theme-delete 32f-theme-file-gone 32g-theme-long-names
          18-builder-filter 19-builder-chapter 20-builder-range 20-builder-range-dark 21-builder-fixing
          21-builder-fixing-smallest
          33-breaks-large 33-breaks-large-dark 33-breaks-large-smallest 34-breaks-grid 34-breaks-grid-dark
          35-breaks-cut-verse 36-builder-whole-chapter 37-builder-across-chapters
          38-inspector-entry 38b-inspector-list-mode 39-review-suggestions 40-review-moved
          60-preview-fill 60-preview-fill-dark 60b-preview-fill-two-languages 60b-preview-fill-two-languages-dark
          61-breaks-fill-large
          50-translations-readable 51-translations-newer-format 52-translations-notes 53-translations-empty
          54-translations-import-step 55-translations-import-id-used 56-translations-import-refused
          57-translations-imported 59-translation-cant-load 59b-export-one-language
          50-translations-readable-dark 51-translations-newer-format-dark 52-translations-notes-dark
          53-translations-empty-dark 54-translations-import-step-dark 55-translations-import-id-used-dark
          56-translations-import-refused-dark 57-translations-imported-dark
          59-translation-cant-load-dark 59b-export-one-language-dark)
# Pictures whose region file must name a region: the state they show is the one asked for.
REGIONS=("50-translations-readable translations.row.propresenter:readable"
         "50-translations-readable-dark translations.row.propresenter:readable"
         "51-translations-newer-format translations.row.propresenter:newer"
         "51-translations-newer-format-dark translations.row.propresenter:newer"
         "52-translations-notes translations.row.propresenter:notes"
         "52-translations-notes-dark translations.row.propresenter:notes"
         "59-translation-cant-load problem"
         "59-translation-cant-load-dark problem"
         "15-review-states-smallest toolbar.issues"
         "15-review-states-dark-smallest toolbar.issues"
         "16b-review-adding review.add.button"
         "16b-review-adding review.add.typedIn"
         "16c-review-adding-smallest review.add.button"
         "16c-review-adding-smallest review.add.typedIn"
         "15b-review-dense review.add.typedIn"
         "17-review-empty review.add.button"
         "17-review-empty-dark review.add.button"
         "59b-export-one-language export.item.1"
         "59b-export-one-language-dark export.item.1"
         "12f-export-copyright export.copyright"
         "12f-export-copyright-dark export.copyright"
         "61-breaks-fill-large preview.large.note"
         "60-preview-fill preview.slide.2"
         "60b-preview-fill-two-languages preview.slide.2")
LIMIT=180   # seconds a run may take (the walk writes about 113 pictures, about 1 s each)

THEME="$HOME/Documents/ProPresenter/Themes/Basic theme/Theme"
THEME_ARGS=()
if [ -f "$THEME" ]; then
  THEME_ARGS=(--theme "$THEME")
  theme_stamp="$(stat -f '%m %z' "$THEME")"
  echo "theme: $THEME (only read, through the app's copy)"
else
  echo "theme: none at $THEME; the pictures show the missing-theme states"
fi

# Waits for process $1 up to LIMIT seconds; stops it and fails after that.
wait_for() {
  local pid="$1" what="$2" waited=0
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge "$LIMIT" ]; then
      kill "$pid" 2>/dev/null || true
      pkill -f "$APP/Contents/MacOS/BibleSlides" 2>/dev/null || true
      echo "error: $what still running after ${LIMIT}s (is a macOS privacy prompt waiting for an answer?)" >&2
      exit 1
    fi
    sleep 1
    waited=$((waited + 1))
  done
}

# Fails unless folder $1 holds every picture and region file; prints the pictures' sizes.
check_pictures() {
  local folder="$1" what="$2" name size
  for name in "${PICTURES[@]}"; do
    if [ ! -s "$folder/$name.png" ] || [ ! -s "$folder/$name.regions.json" ]; then
      echo "error: $what wrote no $name.png and $name.regions.json in $folder" >&2
      exit 1
    fi
    size="$(sips -g pixelWidth -g pixelHeight "$folder/$name.png" | awk '/pixel/ { printf "%s ", $2 }')"
    echo "  $name.png ${size% }"
  done
  local pair region
  for pair in "${REGIONS[@]}"; do
    name="${pair%% *}"
    region="${pair#* }"
    if ! grep -qF "\"$region\"" "$folder/$name.regions.json"; then
      echo "error: $what's $name.regions.json names no region $region: the picture shows another state" >&2
      exit 1
    fi
  done
}

# 1. The binary inside the bundle.
DIRECT="$WORK/pictures-direct"
rm -rf "$DIRECT"
"$APP/Contents/MacOS/BibleSlides" --screenshots "$DIRECT" ${THEME_ARGS[@]+"${THEME_ARGS[@]}"} --bibles "$BIBLES" \
    > "$WORK/direct.log" 2>&1 &
pid=$!
wait_for "$pid" "the app's binary"
status=0
wait "$pid" || status=$?
if [ "$status" -ne 0 ]; then
  echo "error: the app's binary ended with $status:" >&2
  cat "$WORK/direct.log" >&2
  exit 1
fi
echo "the binary inside the bundle: exit 0"
check_pictures "$DIRECT" "the app's binary"

# 2. Through LaunchServices, as Finder opens it. An app opened this way answers for itself to
# macOS's privacy rules: its first read or write in ~/Documents (the church's theme, an OUT
# there) waits on the prompt for the Documents folder. So it gets only paths in a temporary
# folder: a copy of the theme (or a theme file that doesn't exist) and the pictures' folder,
# moved into the work folder afterwards. `open` returns its own status, not the app's: the
# pictures are the proof.
OPENED="$WORK/pictures-open"
rm -rf "$OPENED"
OPEN_THEME="$LAUNCHED/theme/Theme"
mkdir -p "$LAUNCHED/theme"
if [ -f "$THEME" ]; then cp "$THEME" "$OPEN_THEME"; fi
open -n -W --stdout "$WORK/open.log" --stderr "$WORK/open.log" "$APP" \
    --args --screenshots "$LAUNCHED/pictures" --theme "$OPEN_THEME" --bibles "$BIBLES" &
pid=$!
wait_for "$pid" "the app opened by LaunchServices"
status=0
wait "$pid" || status=$?
if [ "$status" -ne 0 ]; then
  echo "error: open ended with $status:" >&2
  cat "$WORK/open.log" >&2 2>/dev/null || true
  exit 1
fi
if [ -d "$LAUNCHED/pictures" ]; then mv "$LAUNCHED/pictures" "$OPENED"; fi
echo "opened through LaunchServices:"
check_pictures "$OPENED" "the app opened by LaunchServices"

if [ -n "${theme_stamp:-}" ] && [ "$(stat -f '%m %z' "$THEME")" != "$theme_stamp" ]; then
  echo "error: the theme file changed while the app ran: $THEME (PL-2)" >&2
  exit 1
fi

echo "ok: Bible Slides.app builds, is signed, and launches both ways"
