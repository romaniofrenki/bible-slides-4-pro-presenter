---
date: 2026-12-07
area: tech
status: accepted
---

# 0005: The app works in its own model; ProPresenter's format lives in one module

## Context

The app writes `.pro` files, whose format is defined by protobuf files taken from ProPresenter's own binary ([libraries](../research/2026-12-07-pro-libraries.md)). The format grows with each release and could be restructured. The writer needs about 8 field paths of a schema of about 2,000 lines, because it copies the theme's layout slides ([format](../research/2026-12-07-pro-file-format.md)). The planner, the preview and manual splitting need data the format has no fields for: verse IDs, fit results and flags. The app never opens or edits existing `.pro` files, and it has no output other than ProPresenter.

## Decision

- **The core is the problem, not the format.** `SlidesCore` works with passages, planned slides and a `Deck` (groups → slides → text per box). It never imports the generated types.
- **One deep module holds the format.** `ProPresenterFormat` reads themes (`ProThemeFile` → `Theme`) and writes presentations (`write(deck, theme) -> Data`).
  - It is the only target that depends on the generated schema, and the dependency graph lets the compiler enforce that.
  - The generated types are used directly inside it, without any wrapper.
- **One target version.** The schema and the version stamp are pinned to the ProPresenter installed on the development Mac (21.2 now). The app shows which version that is. There is no support for several versions side by side.
- **No seam without two adapters.** No exporter protocol and no delivery protocol until a second implementation exists.

## Rejected

- **The generated types as the app's model.** Format knowledge would spread into the planner, the preview and the tests. A renamed field would touch 4–5 modules, and verse IDs would need side tables.
- **Our own mirror of ProPresenter's structure (presentation, cue, slide, element) plus a translator.** It would mean three models and two translations. The mirror copies wrappers that are accidents of the format. Real restructuring would still change it, so it only shields against renames.
- **Hand-patching protobuf bytes without generated types.** That is not a separate architecture, only a way to implement `ProPresenterFormat`. It stays the fallback if `swift-protobuf` is not approved.
