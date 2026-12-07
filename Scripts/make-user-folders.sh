#!/bin/bash
# Builds the two folders for the checks only the user can do (docs/system/cli.md):
#
#   fit-check/  the Mac mini fit check (E01-T05): the slides-cli tool with its resource bundles,
#               the oracle files, expected.txt (this Mac's own result) and a README.
#   phase-1/    the phase 1 import check (E04-T05): a sample list, phase-1-ru.pro made from it
#               over the church's real theme, the printed deck, the tool's report and a CHECKLIST.
#
# Builds slides-cli in release mode from the checkout this script is in. Writes only under the
# main checkout's gitignored local/out/for-user/, or under OUT=<dir> when given. The oracle
# files come from the main checkout's local/oracle/ (or ORACLE_DIR=<dir>); they hold
# copyrighted text, so the folders are never committed. The church's theme is only read: the
# tool reads it from a copy in a temporary folder (PL-2).
#
# Usage: Scripts/make-user-folders.sh            (or OUT=<dir> Scripts/make-user-folders.sh)
set -euo pipefail

CHECKOUT="$(cd "$(dirname "$0")/.." && pwd)"
# The main checkout: the folder of the repository's shared .git, also from a worktree.
if COMMON="$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" \
    && [ "$(basename "$COMMON")" = ".git" ]; then
  MAIN="$(dirname "$COMMON")"
else
  MAIN=""
fi
if [ -z "${OUT:-}" ]; then
  if [ -z "$MAIN" ]; then
    echo "error: not in a git checkout of this repo; give OUT=<dir>" >&2
    exit 2
  fi
  OUT="$MAIN/local/out/for-user"
fi

# An absolute path with symbolic links resolved as far as it exists, `.` and `..` applied to the
# rest, and a /System/Volumes/Data prefix taken off (the data volume's folders are reachable
# both ways).
resolve() {
  local path="$1" rest="" part result=""
  case "$path" in /*) ;; *) path="$PWD/$path" ;; esac
  while [ ! -d "$path" ]; do
    rest="/$(basename "$path")$rest"
    path="$(dirname "$path")"
  done
  path="$(cd "$path" && pwd -P)$rest"
  local IFS=/
  set -f
  for part in $path; do
    case "$part" in
      "" | .) ;;
      ..) result="${result%/*}" ;;
      *) result="$result/$part" ;;
    esac
  done
  set +f
  shopt -s nocasematch
  case "$result" in /System/Volumes/Data/*) result="${result#/System/Volumes/Data}" ;; esac
  shopt -u nocasematch
  echo "${result:-/}"
}

# PL-2, before anything is created or built: never into ProPresenter's folders, by path (case
# ignored, as the Mac's file system does) and by identity (device and inode) of every existing
# folder on the way up, as OutputLocation checks it. The tool checks the .pro itself as well.
refuse_protected() {
  local out protected folder ancestor
  out="$(resolve "$1")"
  for protected in "$HOME/Documents/ProPresenter" "$HOME/Library/Application Support/RenewedVision" \
                   "/Library/Application Support/RenewedVision"; do
    folder="$(resolve "$protected")"
    shopt -s nocasematch
    case "$out/" in "$folder/"* | "$protected/"*)
      echo "error: refused: $1 is inside ProPresenter's folder $protected (PL-2)" >&2
      exit 2 ;;
    esac
    shopt -u nocasematch
    [ -d "$protected" ] || continue
    ancestor="$out"
    while :; do
      if [ -e "$ancestor" ] && [ "$(stat -f '%d:%i' "$ancestor")" = "$(stat -f '%d:%i' "$protected")" ]; then
        echo "error: refused: $1 is inside ProPresenter's folder $protected (PL-2)" >&2
        exit 2
      fi
      [ "$ancestor" = "/" ] && break
      ancestor="$(dirname "$ancestor")"
    done
  done
}
refuse_protected "$OUT"

ORACLE_DIR="${ORACLE_DIR:-${MAIN:+$MAIN/local/oracle}}"
if [ -z "$ORACLE_DIR" ] || ! ls "$ORACLE_DIR"/*.slides.json >/dev/null 2>&1; then
  echo "error: no oracle files (*.slides.json) in ${ORACLE_DIR:-local/oracle}; give ORACLE_DIR=<dir>" >&2
  exit 2
fi

mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
echo "building slides-cli (release) in $CHECKOUT"
(cd "$CHECKOUT" && swift build -c release --product slides-cli >/dev/null)
BIN="$(cd "$CHECKOUT" && swift build -c release --show-bin-path)"

FIT="$OUT/fit-check"
PHASE="$OUT/phase-1"
rm -rf "$FIT" "$PHASE"
mkdir -p "$FIT/oracle" "$PHASE"

# --- fit-check/ ---------------------------------------------------------------------------
# The tool and every resource bundle beside it: the bundled Synodal and the book names live in
# SlidesCore's bundle, and the tool looks for its bundles next to itself.
cp "$BIN/slides-cli" "$FIT/"
bundles=0
for bundle in "$BIN"/*.bundle "$BIN"/*.resources; do
  [ -e "$bundle" ] || continue
  cp -R "$bundle" "$FIT/"
  bundles=$((bundles + 1))
done
if [ "$bundles" -eq 0 ]; then
  echo "error: no resource bundle next to the built slides-cli in $BIN" >&2
  exit 1
fi
cp "$ORACLE_DIR"/*.slides.json "$FIT/oracle/"
# Round 1's boxes (committed, Synodal text only) hold the 19th split point.
if [ -f "$CHECKOUT/spikes/fit/boxes.json" ]; then
  cp "$CHECKOUT/spikes/fit/boxes.json" "$FIT/oracle/round-1.slides.json"
fi

# The copied tool, run from its own folder, as on the Mac mini.
if ! (cd "$FIT" && ./slides-cli fit-check oracle/*.slides.json > expected.txt); then
  echo "error: the fit check fails on this Mac:" >&2
  cat "$FIT/expected.txt" >&2
  exit 1
fi
RESULT="$(tail -n 1 "$FIT/expected.txt")"
echo "fit check on this Mac: $RESULT"

MACOS="$(sw_vers -productVersion)"
cat > "$FIT/README.md" <<EOF
# The fit check on the Mac mini (E01-T05)

This folder holds the \`slides-cli\` tool (with its resource bundles: keep them next to it), the
oracle files (\`oracle/\`: ProPresenter's own slides from the reference presentations) and
\`expected.txt\`, the result on the MacBook (macOS $MACOS): **$RESULT**.

The tool needs macOS 14 or later.

The oracle files hold copyrighted Bible text (KJ21). Delete this folder from the Mac mini when
you are done, and never share or commit it.

## Steps

1. Copy this whole folder (\`fit-check\`) to the Mac mini, for example into Downloads.
2. Open Terminal and go into the folder:

       cd ~/Downloads/fit-check

3. Let macOS open the tool. It isn't signed, so macOS may block it ("cannot be opened" or
   "Apple could not verify"). Either remove the download flag from the whole folder:

       xattr -dr com.apple.quarantine .

   or run step 4 once, let it be blocked, then open System Settings ▸ Privacy & Security, click
   "Open Anyway" next to \`slides-cli\`, and run step 4 again. (On macOS 14, right-click
   \`slides-cli\` in Finder ▸ Open also works; from macOS 15 on it doesn't.)
4. Run the fit check, keep its output, and see the tool's own exit code:

       ./slides-cli fit-check oracle/*.slides.json > mac-mini.txt; echo "exit code \$?"
       cat mac-mini.txt

5. Compare with the MacBook (\`expected.txt\`). What must match: the exit code is 0 and the
   last line of \`mac-mini.txt\` reads \`$RESULT\`. A line with \`MISMATCH\` means the Mac
   mini wraps a slide differently. Small differences in the heights or line counts of the
   other lines don't fail the check, but they are worth sending back: send \`mac-mini.txt\`
   in any case. It holds names and numbers only, never the slides' text.
6. Note the versions: macOS (Apple menu ▸ About This Mac) and ProPresenter
   (ProPresenter ▸ About ProPresenter). Check that \`Basic theme\` is in ProPresenter's themes
   and that Helvetica Neue is installed (Font Book).
7. Delete this folder (it holds copyrighted text).
EOF

# --- phase-1/ -----------------------------------------------------------------------------
# A repeated reference (1 and 5), passages that join (2, 3), a break by hand (entry 3 at verse 5)
# and one verse known to be too long for a slide (6, Esther 8:9).
cat > "$PHASE/list.txt" <<'EOF'
Ин 3:16
Пс 22:1-6
Мф 5:3-12
Рим 8:28
Ин 3:16
Есф 8:9
EOF
MAKE_ARGS=(--break 3=5)

# The church's real theme at its default path, only read: the tool copies it to a temporary folder.
status=0
(cd "$PHASE" && "$FIT/slides-cli" make list.txt -o phase-1-ru.pro --name "phase-1-ru" "${MAKE_ARGS[@]}" > report.txt) || status=$?
if [ "$status" -ne 0 ]; then
  echo "error: slides-cli make ended with $status:" >&2
  cat "$PHASE/report.txt" >&2
  exit 1
fi
if ! (cd "$PHASE" && "$FIT/slides-cli" make list.txt --print-deck --name "phase-1-ru" "${MAKE_ARGS[@]}" \
        > deck.txt 2>/dev/null); then
  echo "error: slides-cli make --print-deck failed" >&2
  exit 1
fi

# From the report: `N. <entry> → <group>, k slides`, then `   slide i "<label>": <box> <issue>`.
flagged="$(awk '
  /^[0-9]+\. / { entry = $1; sub(/\.$/, "", entry); group = $0; sub(/^.* → /, "", group); sub(/, [0-9]+ slides?$/, "", group); next }
  /^   slide / { slide = $0; sub(/^   /, "", slide); print "- [ ] " group " (entry " entry "), " slide }
' "$PHASE/report.txt")"
[ -n "$flagged" ] || flagged="(none: the tool flagged no slide)"
slides="$(grep -c '^- ' "$PHASE/deck.txt")"

cat > "$PHASE/CHECKLIST.md" <<EOF
# The phase 1 import check (E04-T05)

\`phase-1-ru.pro\` was written by \`slides-cli make\` from \`list.txt\` over the church's
\`Basic theme\`, with the bundled Synodal and \`${MAKE_ARGS[*]}\`. \`deck.txt\` is the deck as text
($slides slides), \`report.txt\` the tool's report.

The list: a repeated reference (entries 1 and 5), passages that join (2 and 3), a break by hand
(entry 3 starts a new slide at verse 5) and a verse known to be too long for a slide (6).

## Steps

- [ ] \`File ▸ Import ▸ File…\`, choose \`phase-1-ru.pro\` from this folder, a library, no playlist. It imports without a warning.
- [ ] Each group has its name and color; the two groups \`Иоанна 3:16\` stay two groups, and recoloring one leaves the other alone.
- [ ] The slides look like \`BibleVerses Regular\`: the verse numbers small and raised, the reference right-aligned below; joined verses read as one paragraph.
- [ ] \`Матфея 5:3-12\` has a new slide starting at verse 5 (the break by hand).
- [ ] No slide shows the yellow overflow rectangle, except the flagged ones below.
- [ ] Edit one slide's text, save, close and reopen the presentation: it opens as saved.
- [ ] Drag the same file from Finder onto the library: it imports the same way.
- [ ] Delete the imported presentations afterwards.

## The slides the tool flagged

Look at each in ProPresenter: an overflow should show the yellow rectangle, a tight slide should
just fit.

$flagged
EOF

echo "wrote:"
(cd "$OUT" && find fit-check phase-1 -maxdepth 1 -type f -print0 | xargs -0 ls -l | awk '{ print "  " $5 "\t" $9 }')
echo "  fit-check/oracle: $(ls "$FIT/oracle" | tr '\n' ' ')"
echo "sample list: $slides slides; flagged: $(grep -c '^   slide ' "$PHASE/report.txt" || true)"
