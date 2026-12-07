---
status: todo
depends_on: [E04-T03, E02-T03]
---

# E04-T04: The command-line tool

A list file in, a `.pro` file out; never into ProPresenter's folders.

Covers: PL-2

## Acceptance

- [ ] `slides-cli make <list.txt> -o <file.pro>` writes a presentation that the format module validated. Its options, its per-line colors and its `--break` form are those of the [design](../../designs/app.md#command-line-tool). It prints what happened to each entry and each slide's issues, and its exit code says whether everything went through.
- [ ] `--print-deck` prints the deck as text that is stable between runs.
- [ ] `OutputLocation.check` refuses a path inside `~/Documents/ProPresenter`, `~/Library/Application Support/RenewedVision` or `/Library/Application Support/RenewedVision`, also through a symbolic link or `..`; the tool refuses to write there and says why (PL-2). Tests use a made-up home folder.
- [ ] The theme is read from a copy in a temporary folder.
- [ ] The tool shows the target ProPresenter version, and warns when the installed one differs.
- [ ] `slides-cli fit-check <oracle files>` reports the split points and mismatches of ProPresenter's own slides with the app's measurer. A script builds the folder for the Mac mini check ([E01-T05](../E01-spikes/T05-mac-mini-fit-check.md)) under `local/out/for-user/fit-check/`: the tool, the oracle files and a `README` with the exact commands.
- [ ] The argument handling is tested without running the binary; one test runs the built tool end to end on a sample list into a temporary folder.
- [ ] The format gate: the written file decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields.
- [ ] `docs/system/` describes the tool.

## Sub-tickets

- [ ] `OutputLocation`.
- [ ] The `make` command: arguments, the list file's colors and breaks, output and messages.
- [ ] `--print-deck` and `fit-check`; the Mac mini folder.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
