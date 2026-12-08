#!/bin/bash
# Builds the folders for the checks only the user can do (docs/system/cli.md):
#
#   fit-check/  the Mac mini fit check (E01-T05): the slides-cli tool with its resource bundles,
#               the oracle files, expected.txt (this Mac's own result) and a README.
#   phase-1/    the phase 1 import check (E04-T05): a sample list, phase-1-ru.pro made from it
#               over the church's real theme, the printed deck, the tool's report and a CHECKLIST.
#   phase-2/    the two-language import check (E05-T06): the same, Synodal over KJV, as
#               phase-2-ru-en.pro; its CHECKLIST also names the split verse and the slides
#               with a moved reference box.
#   phase-4/    the Bibles check (E08-T04, E08-T05): the church's installed RST over the bundled KJV
#               with the translation name, and the installed KJ21 alone, each read through a copy;
#               a test import file for the Translations sheet and a CHECKLIST with E08-T05's steps.
#               A Bible that isn't installed is skipped, with a line saying so.
#   e09/        the fill mode check (E09-T04): a list over several filled slides, its .pro with
#               --mode fill in one language and in two (Synodal over KJV), each with its deck and
#               report, and a CHECKLIST with the import steps.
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

# PL-2, before anything is created or built: never into ProPresenter's folders (the check the
# scripts share, as OutputLocation checks it). The tool checks the .pro itself as well.
# shellcheck source=lib/propresenter-folders.sh
source "$CHECKOUT/Scripts/lib/propresenter-folders.sh"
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
PHASE2="$OUT/phase-2"
PHASE4="$OUT/phase-4"
rm -rf "$FIT" "$PHASE" "$PHASE2" "$PHASE4"
mkdir -p "$FIT/oracle" "$PHASE" "$PHASE2" "$PHASE4/import"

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

# Writes <name>.pro, report.txt and deck.txt into folder $1 from its list.txt with the copied
# tool, over the church's real theme at its default path, only read: the tool copies it to a
# temporary folder. Fails unless `make` ends with 0. The arguments after the name go to `make`.
# The report and the deck are named ${FILES_PREFIX}report.txt and ${FILES_PREFIX}deck.txt.
FILES_PREFIX=""
LIST_FILE="list.txt"
make_presentation() {
  local folder="$1" name="$2" status=0
  shift 2
  (cd "$folder" && "$FIT/slides-cli" make "$LIST_FILE" -o "$name.pro" --name "$name" "$@" > "${FILES_PREFIX}report.txt") || status=$?
  if [ "$status" -ne 0 ]; then
    echo "error: slides-cli make ended with $status:" >&2
    cat "$folder/${FILES_PREFIX}report.txt" >&2
    exit 1
  fi
  if ! (cd "$folder" && "$FIT/slides-cli" make "$LIST_FILE" --print-deck --name "$name" "$@" > "${FILES_PREFIX}deck.txt" 2>/dev/null); then
    echo "error: slides-cli make --print-deck failed" >&2
    exit 1
  fi
}

# A report's flagged slides as checkboxes. The report has `N. <entry> → <group>, k slides[; …]`,
# then `   slide i "<label>": <box> <issue>, …`.
flagged_slides() {
  local flagged
  flagged="$(awk '
    /^[0-9]+\. / { entry = $1; sub(/\.$/, "", entry); group = $0; sub(/^.* → /, "", group); sub(/, [0-9]+ slides?(;.*)?$/, "", group); next }
    /^   slide / { slide = $0; sub(/^   /, "", slide); print "- [ ] " group " (entry " entry "), " slide }
  ' "$1")"
  echo "${flagged:-(none: the tool flagged no slide)}"
}

make_presentation "$PHASE" phase-1-ru "${MAKE_ARGS[@]}"
flagged="$(flagged_slides "$PHASE/report.txt")"
slides="$(grep -c '^- ' "$PHASE/deck.txt")"
moved1="$(grep -c '(moved up [0-9]* pt)' "$PHASE/deck.txt" || true)"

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
- [ ] On slides with short text, the reference sits right under its verse text, with nothing overlapping: the lines of \`deck.txt\` marked \`(moved up N pt)\` ($moved1 boxes).
- [ ] No slide shows the yellow overflow rectangle, except the flagged ones below.
- [ ] Edit one slide's text, save, close and reopen the presentation: it opens as saved.
- [ ] Drag the same file from Finder onto the library: it imports the same way.
- [ ] Delete the imported presentations afterwards.

## The slides the tool flagged

Look at each in ProPresenter: an overflow should show the yellow rectangle, a tight slide should
just fit.

$flagged
EOF

# --- phase-2/ -----------------------------------------------------------------------------
# Typed in the Synodal's numbering: a Psalm whose numbers differ (1: Psalm 23 in the KJV), a
# verse too long for the two-language verse box, split into parts (2, Esther 8:9), short verses
# whose reference boxes move up (3, 4) and a verse without a KJV counterpart (5: Psalm 50:2),
# broken onto a slide of its own so that its English boxes are empty.
cat > "$PHASE2/list.txt" <<'EOF'
Пс 22:1-6
Есф 8:9
Ин 11:35
1 Фес 5:16-18
Пс 50:1-2
EOF
MAKE_ARGS2=(--translation russyn --translation2 kjv --break 5=2)
make_presentation "$PHASE2" phase-2-ru-en "${MAKE_ARGS2[@]}"
flagged2="$(flagged_slides "$PHASE2/report.txt")"
slides2="$(grep -c '^- ' "$PHASE2/deck.txt")"
# Each group with slides flagged `split`, and into how many parts: one slide each.
split="$(awk '
  /^[0-9]+\. / { group = $0; sub(/^.* → /, "", group); sub(/, [0-9]+ slides?(;.*)?$/, "", group); next }
  /^   slide .* split/ { if (!(group in parts)) order[++n] = group; parts[group]++ }
  END { for (i = 1; i <= n; i++) printf "%s`%s` in %d parts", (i > 1 ? ", " : ""), order[i], parts[order[i]] }
' "$PHASE2/report.txt")"
if [ -z "$split" ]; then
  echo "error: no verse of phase-2/list.txt is split; the list needs a longer one" >&2
  exit 1
fi
# Each moved box, from the printed deck: `## <group>  #RRGGBB`, `- <label>`, then
# `    <box>: <text> (n lines) (moved up n pt)`.
moved="$(awk '
  /^## / { group = $0; sub(/^## /, "", group); sub(/  [#-][0-9A-F]*$/, "", group); slide = 0; next }
  /^- / { slide++; label = substr($0, 3); next }
  /\(moved up [0-9]+ pt\)/ {
    box = $0; sub(/^    /, "", box); sub(/: .*$/, "", box)
    match($0, /\(moved up [0-9]+ pt\)/); mark = substr($0, RSTART + 1, RLENGTH - 2)
    print "- [ ] " group ", slide " slide " \"" label "\": " box ", " mark
  }
' "$PHASE2/deck.txt")"
[ -n "$moved" ] || moved="(none: no reference box moves)"
# Each slide with empty boxes (`    <box>:  (0 lines)`), from the printed deck.
empty="$(awk '
  /^## / { group = $0; sub(/^## /, "", group); sub(/  [#-][0-9A-F]*$/, "", group); slide = 0; next }
  /^- / { if (boxes != "") print line boxes; slide++; label = substr($0, 3); line = "- [ ] " group ", slide " slide " \"" label "\": "; boxes = ""; next }
  /^    .*:  \(0 lines\)/ { box = $0; sub(/^    /, "", box); sub(/:  \(0 lines\).*$/, "", box); boxes = boxes (boxes == "" ? "" : ", ") box }
  END { if (boxes != "") print line boxes }
' "$PHASE2/deck.txt")"
[ -n "$empty" ] || empty="(none: every box has text)"
# From the report: `N. <entry> → <group>, k slides; numbering differs: <ref> / <ref>`.
numbering="$(sed -n -E 's/^[0-9]+\. .*; numbering differs: (.*)$/- \1/p' "$PHASE2/report.txt")"
[ -n "$numbering" ] || numbering="(none: the tool found no numbers that differ)"

cat > "$PHASE2/CHECKLIST.md" <<EOF
# The two-language import check (E05-T06)

\`phase-2-ru-en.pro\` was written by \`slides-cli make\` from \`list.txt\` over the church's
\`Basic theme\` (\`BibleVerses Double Lang\`), with the bundled Synodal over the bundled KJV
(\`${MAKE_ARGS2[*]}\`) and the list typed in the Synodal's numbering.
\`deck.txt\` is the deck as text ($slides2 slides), \`report.txt\` the tool's report.

The list: a Psalm whose numbers differ (entry 1), a verse too long for one slide (2), short
verses whose reference boxes move up (3 and 4) and a verse with no KJV counterpart (5), which
the break by hand puts on a slide of its own, so that its English side is empty.

- **The split verse:** $split.
- **Numbers that differ** between the two translations, Synodal / KJV:

$numbering

## Steps

- [ ] \`File ▸ Import ▸ File…\`, choose \`phase-2-ru-en.pro\` from this folder, a library, no playlist. It imports without a warning.
- [ ] The slides look like \`BibleVerses Double Lang\`: Russian on top, English below, each with its own reference and its own verse numbers (\`Псалом 22:1\` over \`Psalm 23:1\`).
- [ ] On slides with short text, each reference sits right under its verse text, and nothing overlaps (the slides listed below).
- [ ] The split verse ($split) continues on the next slide in both languages.
- [ ] No slide shows the yellow overflow rectangle, except the flagged ones below.
- [ ] Delete the imported presentation afterwards.

## The slides with a moved reference box

The tool moved these reference boxes up by the lines their verse box leaves empty. Each should
sit right under its verse text, as far below it as on a full slide. A reference box not listed
here keeps the layout's place.

$moved

## The slides with empty boxes

These boxes are empty: the language has no verse on the slide. The slide is flagged
\`no counterpart\` below, and an empty verse box leaves its reference box where the layout has
it: it is not in the list above.

$empty

## The slides the tool flagged

Look at each in ProPresenter: a \`split\` slide continues on the next one; \`no counterpart\`
leaves that language's boxes empty, or shows only the verses that have one; an overflow should
show the yellow rectangle; a tight slide should just fit.

$flagged2
EOF

# --- phase-4/ -----------------------------------------------------------------------------
# The installed Bibles (E08-T01), read by the tool through a copy: the church's RST as language 1
# over the bundled KJV, and the KJ21 alone with its name on the last slide only. The list is typed
# in the Synodal's numbering (Psalm 22 whole: its title is verse 0 of the RST, a passage over
# several slides, and Psalm 50:1-2, whose two verses the KJV gives as one title, so that the break by
# hand at verse 2 leaves its English side empty: a verse with no KJV counterpart).
cat > "$PHASE4/list.txt" <<'EOF'
Пс 22
Мф 5:3-12
Пс 50:1-2
EOF

# The KJ21 alone has no verse for the entry the KJV lacks, and an entry the tool can't read ends
# the run with 1: its list is the first two entries.
head -n 2 "$PHASE4/list.txt" > "$PHASE4/list-kj21.txt"

# The installed Bible's file: ProPresenter's folder of the user first, then the Mac's (read only).
find_bible() {
  local name="$1" folder
  for folder in "$HOME/Library/Application Support/RenewedVision/RVBibles/v2" \
                "/Library/Application Support/RenewedVision/RVBibles/v2"; do
    if [ -f "$folder/$name" ]; then
      echo "$folder/$name"
      return 0
    fi
  done
  return 1
}

SKIPPED4=""
slides4=0
RST="$(find_bible rst-ru.rvbible || true)"
KJ21="$(find_bible kjv21-en.rvbible || true)"
flagged4_rst="(not made)"
flagged4_kj21="(not made)"
if [ -n "$RST" ]; then
  FILES_PREFIX="rst-kjv-"
  make_presentation "$PHASE4" phase-4-rst-kjv --translation "$RST" --translation2 kjv --translation-name --break 3=2
  flagged4_rst="$(flagged_slides "$PHASE4/rst-kjv-report.txt")"
  slides4=$((slides4 + $(grep -c '^- ' "$PHASE4/rst-kjv-deck.txt")))
else
  SKIPPED4="$SKIPPED4- \`phase-4-rst-kjv.pro\` was not made: the RST (\`rst-ru.rvbible\`) isn't installed in ProPresenter's Bible folders.
"
  echo "skipped phase-4-rst-kjv.pro: the RST (rst-ru.rvbible) isn't installed"
fi
if [ -n "$KJ21" ]; then
  FILES_PREFIX="kj21-"
  LIST_FILE="list-kj21.txt"
  make_presentation "$PHASE4" phase-4-kj21 --translation "$KJ21" --typed-in russyn --reference last --translation-name
  flagged4_kj21="$(flagged_slides "$PHASE4/kj21-report.txt")"
  slides4=$((slides4 + $(grep -c '^- ' "$PHASE4/kj21-deck.txt")))
else
  SKIPPED4="$SKIPPED4- \`phase-4-kj21.pro\` was not made: the KJ21 (\`kjv21-en.rvbible\`) isn't installed in ProPresenter's Bible folders.
"
  echo "skipped phase-4-kj21.pro: the KJ21 (kjv21-en.rvbible) isn't installed"
fi
FILES_PREFIX=""
LIST_FILE="list.txt"

# The bundled KJV under another ID and name, to import on the Translations sheet (SRC-5).
KJV_JSON="$CHECKOUT/Sources/SlidesCore/Resources/translations/kjv.json"
python3 -I - "$KJV_JSON" "$PHASE4/import/kjv-test.json" <<'EOF'
import json, sys
with open(sys.argv[1], encoding="utf-8") as source:
    translation = json.load(source)
translation["info"]["id"] = "kjv-test"
translation["info"]["name"] = "KJV (test import)"
with open(sys.argv[2], "w", encoding="utf-8") as target:
    json.dump(translation, target, ensure_ascii=False, indent=2)
    target.write("\n")
EOF

skipped_note=""
[ -z "$SKIPPED4" ] || skipped_note="
## Not made on this Mac

$SKIPPED4
Install the Bible in ProPresenter and run \`Scripts/make-user-folders.sh\` again; the steps below that need it are left out of what you can check.
"
cat > "$PHASE4/CHECKLIST.md" <<EOF
# The Bibles check (E08-T04, E08-T05)

\`phase-4-rst-kjv.pro\` was written by \`slides-cli make\` from \`list.txt\` over the church's \`Basic theme\`:
the installed RST as language 1 over the bundled KJV, \`--translation-name\`. \`phase-4-kj21.pro\`: the
installed KJ21 alone, from \`list-kj21.txt\` (the list without entry 3, which the KJ21 has no verse for, so that the tool leaves it out), \`--reference last --translation-name\`. Each Bible was read through a copy. \`rst-kjv-deck.txt\`
and \`kj21-deck.txt\` are the decks as text ($slides4 slides in all), \`rst-kjv-report.txt\` and \`kj21-report.txt\` the
tool's reports. These files hold copyrighted text (KJ21): never share or commit them.

The list, typed in the Synodal's numbering: Psalm 22 whole (its title is verse 0 in the RST, over the KJV's
own title), a passage over several slides (entry 2), and Psalm 50:1-2 (entry 3), whose two verses are one title in the KJV: the break by hand at verse 2 (\`--break 3=2\`) puts verse 2 on a slide of its own with no English verse.
$skipped_note
## Steps (E08-T05)

- [ ] On the MacBook, in the main checkout on \`main\`: run \`Scripts/make-user-folders.sh\` and \`OUT="\$PWD/local/out/for-user/app" Scripts/make-app.sh\`. They write \`fit-check/\`, \`phase-1/\`, \`phase-2/\`, \`phase-4/\` and \`app/Bible Slides.app\` under \`local/out/for-user/\`.
- [ ] **The Mac mini fit check:** copy \`fit-check/\` to the Mac mini and run it as its \`README.md\` says. Note the macOS and ProPresenter versions. Delete the folder from the Mac mini afterwards: it holds KJ21 text.
- [ ] **The imports:** \`File ▸ Import ▸ File…\` in ProPresenter, a library, no playlist, for \`phase-1/phase-1-ru.pro\`, \`phase-2/phase-2-ru-en.pro\`, \`phase-4/phase-4-rst-kjv.pro\` and \`phase-4/phase-4-kj21.pro\`. Each imports without a warning; tick each folder's checklist.
- [ ] **ProPresenter's Bibles:** in \`phase-4-rst-kjv.pro\`, the Russian text of each slide is the text ProPresenter's own Bible tool shows for those verses, apart from the cleaner's changes (dashes for \`--\`, curly quotes, no \`^^\`).
- [ ] Each reference in \`phase-4-rst-kjv.pro\` ends with \`(RST)\` or \`(KJV)\`.
- [ ] Psalm 22's title (\`Псалом Давида.\`, unnumbered) opens slide 1 together with verses 1–3, over its English title \`A Psalm of David.\`.
- [ ] In \`phase-4-kj21.pro\`, only the last slide has a reference, ending with \`(KJ21)\`.
- [ ] **The app:** open \`app/Bible Slides.app\`, then \`Translations…\`. Both installed Bibles are listed as usable, the RST numbered \`Synodal (rsc)\` and the KJ21 \`English (eng)\`.
- [ ] Choose the KJ21 for language 2 and check that its row then names its two verses given twice.
- [ ] Choose the RST for language 1, paste \`phase-4/list.txt\`, turn \`Translation name\` on, look through the preview, export, and drag the file into ProPresenter's library. It looks as the preview showed.
- [ ] **Importing:** on the sheet, \`Import…\` \`phase-4/import/kjv-test.json\`, keep its proposal, \`Add\`. It appears under \`Imported\` and in the pickers; choose it for language 2 and see the slides.
- [ ] Choose another translation, then \`Remove…\` the imported one.
- [ ] **On the Mac mini:** copy \`app/\` there, open the app, check that \`Translations…\` lists the Bibles installed on that Mac, and make one short list with an installed Bible and the translation name on. Export it and import it there. Delete the copied folder afterwards.
- [ ] **The look on screen:** on the MacBook and on the Mac mini's output screen, the slides with a translation name read well and nothing overlaps.
- [ ] Tell which words on the screens you'd want different, whether the slides should show the church's short book names for an installed Bible, and whether the Synodal's abbreviation should stay \`Синод.\`.
- [ ] Delete the imported test presentations from ProPresenter. The folders hold KJ21 text: they stay in the gitignored \`local/out/for-user/\` and are never committed.

## The slides the tool flagged

Look at each in ProPresenter: an overflow should show the yellow rectangle, a tight slide should just fit.

RST over KJV:

$flagged4_rst

KJ21:

$flagged4_kj21
EOF

# --- e09/ -------------------------------------------------------------------------------
# The fill mode (SPL-8): passages of long and short verses, so that verses run on from slide to
# slide, in one language and with the KJV under the Synodal.
E09="$OUT/e09"
rm -rf "$E09"
mkdir -p "$E09"
cat > "$E09/list.txt" <<'EOF'
Ин 1:1-14
Рим 8:28-39
Пс 22
EOF
LIST_FILE="list.txt"
FILES_PREFIX="ru-"
make_presentation "$E09" e09-fill-ru --mode fill
FILES_PREFIX="ru-en-"
make_presentation "$E09" e09-fill-ru-en --mode fill --translation russyn --translation2 kjv
FILES_PREFIX=""
# Slides per case, and what `As Many as Fit` makes of the same list.
join_slides() {
  (cd "$E09" && "$FIT/slides-cli" make list.txt --print-deck --name join "$@" 2>/dev/null) | grep -c '^- '
}
fill_ru="$(grep -c '^- ' "$E09/ru-deck.txt")"
fill_ru_en="$(grep -c '^- ' "$E09/ru-en-deck.txt")"
join_ru="$(join_slides)"
join_ru_en="$(join_slides --translation russyn --translation2 kjv)"
# The slides holding a part of a cut verse, from the report: `   slide i "<label>": … split …`.
parts_ru="$(grep -c '^   slide .*split' "$E09/ru-report.txt" || true)"
parts_ru_en="$(grep -c '^   slide .*split' "$E09/ru-en-report.txt" || true)"
flagged9_ru="$(flagged_slides "$E09/ru-report.txt")"
flagged9_ru_en="$(flagged_slides "$E09/ru-en-report.txt")"

cat > "$E09/CHECKLIST.md" <<EOF
# The fill mode check (E09-T04)

\`e09-fill-ru.pro\` and \`e09-fill-ru-en.pro\` were written by \`slides-cli make --mode fill\` from
\`list.txt\` over the church's \`Basic theme\`: the bundled Synodal alone, and the Synodal over the
bundled KJV. \`ru-deck.txt\` and \`ru-en-deck.txt\` are the decks as text, \`ru-report.txt\` and
\`ru-en-report.txt\` the tool's reports.

- **One language:** $fill_ru slides filled ($join_ru with \`As Many as Fit\`); $parts_ru slides hold a part of a cut verse.
- **Two languages:** $fill_ru_en slides filled ($join_ru_en with \`As Many as Fit\`); $parts_ru_en slides hold a part of a cut verse.

## Steps

- [ ] \`File ▸ Import ▸ File…\`, choose \`e09-fill-ru.pro\` from this folder, a library, no playlist. It imports without a warning.
- [ ] Every slide of a group is full to the bottom of its box except the group's last: a verse that doesn't fit whole breaks at the last word that fits and continues at the top of the next slide.
- [ ] A verse's number stands only where the verse begins, never before its continuation.
- [ ] Each slide's reference names every verse it holds a part of: the slide that ends with the start of a verse and the slide that begins with its rest both name it.
- [ ] Import \`e09-fill-ru-en.pro\` the same way. On each slide the Russian and the English hold the same verses, and a verse cut in one language is cut at about the same point in the other.
- [ ] No slide shows the yellow overflow rectangle, except the flagged ones below.
- [ ] Tell whether any cut reads badly (a line left with one or two words), and where.
- [ ] Delete the imported presentations afterwards. This folder is never committed.

## The slides the tool flagged

Look at each in ProPresenter. A slide holding a part of a cut verse is listed as \`split\`; that is the plan working, not an error.

One language:

$flagged9_ru

Two languages:

$flagged9_ru_en
EOF

echo "wrote:"
(cd "$OUT" && find fit-check phase-1 phase-2 phase-4 phase-4/import e09 -maxdepth 1 -type f -print0 | xargs -0 ls -l | awk '{ print "  " $5 "\t" $9 }')
echo "  fit-check/oracle: $(ls "$FIT/oracle" | tr '\n' ' ')"
echo "sample list: $slides slides; flagged: $(grep -c '^   slide ' "$PHASE/report.txt" || true)"
echo "two-language list: $slides2 slides; flagged: $(grep -c '^   slide ' "$PHASE2/report.txt" || true); split: $split"
echo "Bibles list: $slides4 slides in phase-4/"
echo "fill mode list: $fill_ru slides in one language, $fill_ru_en in two (join: $join_ru, $join_ru_en)"
