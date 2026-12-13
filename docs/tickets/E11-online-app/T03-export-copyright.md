---
status: in-progress
depends_on: [E11-T02, E10-T07]
---

# E11-T03: The copyright slide in the app's export

The app's export ends with the copyright slide when a translation in use has a notice, and the Export sheet says so.

Covers: — (extends SRC-11 to the app's export)

## Acceptance

- [x] The export appends `attributionGroup()` to the deck it writes, as the [design](../../designs/online-sources.md#attribution) says; the review and the preview don't change.
- [x] The Export sheet says the presentation ends with the notice, naming the translations, when it does (tested in the view model, made-up notices).
- [x] A written `.pro` with a made-up notice decodes with 0 unknown fields.
- [x] `docs/system/app.md` describes it.

## Sub-tickets

- [x] The export's group and the sheet's sentence; the docs.

## Notes
