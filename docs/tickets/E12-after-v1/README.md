# E12: After the first version

The fixes and reworks the user asked for once the first version was in use.

<<<<<<< HEAD
- **Phase:** none yet; the bigger items (a new look, the slide as the theme, a built-in YouVersion key) get designs first.
- **Designs:** none yet.
=======
- **Phase:** none.
- **Designs:** none.
>>>>>>> 6517fa6 (E12-T02: Scope SRC-13 and the built-in key ticket)
- **Depends on:** E11.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
<<<<<<< HEAD
| [E12-T01](T01-undo-redo-buttons.md) | `Undo` and `Redo` buttons in the toolbar | — | done |
| [E12-T03](T03-offscreen-walk.md) | The screenshot walk's window stays off the visible screen | — | done |

## Exit gate

- **Tests:** `swift test` green on `main`; every skip explained.
- **App:** the `.app` builds and launches; the screenshot walk and the app check pass.
=======
| [E12-T02](T02-built-in-key.md) | The app ships with a built-in, scrambled YouVersion key; a key the user types replaces it | SRC-13 | in-progress |

## Exit gate

- **Tests:** `swift test` green on `main`.
- **App:** the `.app` builds and launches; the screenshot walk and the app check (`Scripts/check-app.sh`) pass.
>>>>>>> 6517fa6 (E12-T02: Scope SRC-13 and the built-in key ticket)
