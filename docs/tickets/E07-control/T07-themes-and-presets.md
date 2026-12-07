---
status: todo
depends_on: [E06-T01]
---

# E07-T07: Any theme's boxes, a guessed mapping, and saved presets

Everything the theme sheet needs, without the sheet: list a theme's layouts and boxes, guess a mapping, check it, and keep presets.

Covers: TH-4

## Acceptance

- [ ] A theme's layouts and text boxes are listed for choosing: each box's name, or `Text box N` for an unnamed one, with its font size and frame, as the [design](../../designs/presentation-output.md#theme-and-slots-th-3-th-4) says.
- [ ] The first guess follows the design: by names, else by shape, with the stated ties; incomplete where the shape gives no reference box. It is pinned for the three layouts of the fixture theme and for layouts with 1, 2, 3 and 5 text boxes.
- [ ] A mapping is checked: a verse box and a reference box per language, all different boxes of one layout; what is missing or used twice is a typed result with its sentence. A verse box that isn't top-aligned or that shrinks its text gives a note, not an error.
- [ ] The presets store keeps named presets in one JSON file in a folder it is given (the app's own folder; never inside ProPresenter's folders, which a test checks; tests use temporary folders): each with an ID, the theme file it was made for relative to the home folder, and the `SlotPreset`, whose own JSON shape is unchanged. It adds, renames, replaces and deletes; the two built-in presets can't be changed or removed; a broken or missing file gives the built-ins and a sentence, never a crash.
- [ ] The app's model holds the ID of the preset for one language and for two, undoable; presets are offered for the current theme file only; an ID that isn't in the store, or whose preset was made for another theme file, falls back to the built-in preset, and the model says which preset is in use.
- [ ] The command-line tool's `--preset <file>` runs a list over another theme with a saved mapping; a test does so with a second fixture theme.
- [ ] `docs/system/` describes the listing, the guess, the checks and the store.

## Sub-tickets

- [ ] Listing, guessing and checking a mapping in the core.
- [ ] The presets store.
- [ ] The model's preset choice and the command-line option.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
