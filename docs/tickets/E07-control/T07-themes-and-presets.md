---
status: todo
depends_on: [E06-T01]
---

# E07-T07: Any theme's boxes, a guessed mapping, and saved presets

Everything the theme sheet needs, without the sheet: list a theme's layouts and boxes, guess a mapping, check it, and keep presets.

Covers: TH-4

## Acceptance

- [x] A theme's layouts and text boxes are listed for choosing: each box's name, or `Text box N` for an unnamed one, with its font size and frame, as the [model](../../system/model.md#any-themes-boxes-the-first-guess-and-the-check-th-3) describes.
- [x] The first guess follows the design: by names, else by shape, with the stated ties; incomplete where the shape gives no reference box. It is pinned for the two layouts of the fixture theme, the three of the second fixture theme, and layouts with 1, 2, 3 and 5 text boxes.
- [x] A mapping is checked: a verse box and a reference box per language, all different boxes of one layout; what is missing or used twice is a typed result with its sentence. A verse box that isn't top-aligned or that shrinks its text gives a note, not an error.
- [x] The presets store keeps named presets in one JSON file in a folder it is given (the app's own folder; never inside ProPresenter's folders, which a test checks; tests use temporary folders): each with an ID, the theme file it was made for relative to the home folder, and the `SlotPreset`, whose own JSON shape is unchanged. It adds, renames, replaces and deletes; the two built-in presets can't be changed or removed; a broken or missing file gives the built-ins and a sentence, never a crash.
- [x] The app's model holds the ID of the preset for one language and for two, undoable; presets are offered for the current theme file only; an ID that isn't in the store, or whose preset was made for another theme file, falls back to the built-in preset, and the model says which preset is in use.
- [x] The command-line tool's `--preset <file>` runs a list over another theme with a saved mapping; a test does so with a second fixture theme.
- [x] `docs/system/` describes the listing, the guess, the checks and the store.

## Sub-tickets

- [x] Listing, guessing and checking a mapping in the core.
- [x] The presets store.
- [x] The model's preset choice and the command-line option.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- The check takes the language count (`check(in:languages:)`): a preset alone can't tell a two-language mapping without language 2 from a one-language one. A box that can't be found is the resolving error's own (`unresolved(SlotPresetError)`) rather than a new "no such layout" case, so a clean check always resolves.
- The guess measures "nearest" from the verse box's bottom centre to the candidate's top centre (side-by-side verse boxes would otherwise cross their references), and never guesses a box without an area. Where no layout has a box for every slot, it takes the first with the most boxes.
- The store keeps the first copy of a file it couldn't read as `presets (unreadable).json` before writing over it, never changes a file from a newer format version, and checks its folder against ProPresenter's folders again on every write. Two stores changing the file at once lose one change; the app keeps one.
- `OutputLocation`'s path resolution and comparison became internal (they were private) so the store compares theme files the same way; nothing about them changed.
- The model reads the store afresh whenever it needs a preset; nothing tells the views when the store changes. The theme sheet (E07-T08), which changes it, refreshes what it shows.
- `problemNotice.offersMapping` is true only when the newest plan failed on the mapping (a `SlotPresetError`, or no box for a language), a saved preset that no longer fits included; never for another problem. No view shows it until E07-T08. Should the app's presets folder be refused, the model keeps a temporary store and the refusal's sentence (`presetsProblem`) for the sheet.
- `--preset` decodes a file as a `StoredPreset` only when it has a `preset` key, so a broken stored preset without that key is reported as a bare `SlotPreset`'s error. Two languages use the second fixture's `Scripture Two`: `Scripture` has three boxes, one short of two languages.
- Not tested here: the live store's folder (`~/Library/Application Support/Bible Slides/`) is only built, never written, by any test or the screenshot walk.
