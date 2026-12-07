---
status: done
depends_on: [E04-T03, E02-T03]
pr: 23
---

# E04-T04: The command-line tool

A list file in, a `.pro` file out; never into ProPresenter's folders.

Covers: PL-2

## Acceptance

- [x] `slides-cli make <list.txt> -o <file.pro>` writes a presentation that the format module validated. Its options, its `--color` and its `--break` form are those of the [design](../../designs/app.md#command-line-tool). It prints what happened to each entry and each slide's issues, and its exit code says whether everything went through.
- [x] A `--break` verse is turned into its verse unit with `passage.unitID(chapter:verse:)` after a first build, and the job is built again with the breaks set. A verse the entry doesn't have, or a verse without its chapter in an entry that spans chapters, is an error that names the entry.
- [x] `--print-deck` prints the deck as text that is the same between runs and between Macs: groups, labels, texts, line counts and issues, no measured heights.
- [x] `OutputLocation.check` refuses a path inside `~/Documents/ProPresenter`, `~/Library/Application Support/RenewedVision` or `/Library/Application Support/RenewedVision`, also through a symbolic link or `..`; the tool refuses to write there and says why (PL-2). Tests use a made-up home folder.
- [x] The theme is read from a copy in a temporary folder.
- [x] The tool shows the target ProPresenter version, and warns when the installed one differs (the check itself is PL-3's, already built).
- [x] `slides-cli fit-check <oracle files>` reports the split points and mismatches of ProPresenter's own slides with the app's measurer. A script builds the folder for the Mac mini check ([E01-T05](../E01-spikes/T05-mac-mini-fit-check.md)) under `local/out/for-user/fit-check/`: the tool, the oracle files and a `README` with the exact commands.
- [x] The argument handling is tested without running the binary; one test runs the built tool end to end on a sample list into a temporary folder.
- [x] The format gate: the written file decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields.
- [x] A script builds the folder for the phase 1 import check ([E04-T05](T05-import-check.md)) under `local/out/for-user/phase-1/`: a sample list (with a repeated reference, a joined passage and a passage with a break), `phase-1-ru.pro` written from it over the church's real theme, and a checklist that names every slide the tool flagged.
- [x] `docs/system/` describes the tool.

## Sub-tickets

- [x] `OutputLocation`.
- [x] The `make` command: arguments, the list file's colors and breaks, output and messages.
- [x] `--print-deck` and `fit-check`; the folders for the Mac mini check and the import check.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **What the script wrote** (`Scripts/make-user-folders.sh`, run once from the ticket's worktree into the main checkout's `local/out/for-user/`, nothing committed): `fit-check/` holds `slides-cli` (14.6 MB) with its two resource bundles, `oracle/` (the three oracle files and round 1's `round-1.slides.json`), `expected.txt` (2.7 KB) and `README.md` (2.1 KB); `phase-1/` holds `list.txt` (6 entries), `phase-1-ru.pro` (36.7 KB, 6 groups, 12 slides), `deck.txt` (4.7 KB), `report.txt` and `CHECKLIST.md`. One slide is flagged: `Есфирь 8:9` slide 1, `bibleVerse` overflow (the known long verse). With the build folder's bundle moved away, the copied tool still made the same deck and the same fit check: it runs from its own folder.
- **The fit check on the MacBook:** 19 split points, 0 mismatches (18 from the three oracle files, 1 from round 1's committed boxes, which the folder includes so that the Mac mini can match E01-T05's 19).
- **PL-2 by identity:** `OutputLocation` also compares folders by device and inode, so another path to the same folder (`/System/Volumes/Data/Users/…`) is refused; the script refuses a protected `OUT` before it creates or builds anything.
- **The format gate:** `phase-1-ru.pro` decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields.
- **Untested here:** the run on the Mac mini (E01-T05: the tool needs macOS 14 or later, and Gatekeeper may block the unsigned tool; the README says how to open it) and the import into ProPresenter (E04-T05).
