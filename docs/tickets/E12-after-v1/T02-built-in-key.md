---
status: in-progress
depends_on: [E11-T07]
---

# E12-T02: The built-in key

The app ships with a built-in YouVersion key, scrambled in the app bundle, and a key the user types still replaces it.

Covers: SRC-13

## Acceptance

- [ ] `Scripts/make-app.sh` takes the key from `YOUVERSION_API_KEY`, else from the main checkout's gitignored `local/youversion.key`, XORs it with a fresh random pad of its length and writes both into `Contents/Resources/online-keys.bin`, in a format with room for more services, documented in [online sources](../../system/online-sources.md). With no key it writes no file and the app behaves as before. The key is never in the source, git, a log or the script's output.
- [ ] A new `KeyStore` adapter in `OnlineSources` reads and unscrambles that file from the bundle it is given; a missing or unreadable file gives no key and doesn't crash. Tested over a temporary folder, with the scrambling and unscrambling round-tripped.
- [ ] The app's key store layers the Keychain key over the built-in one: the typed key wins, `Save` writes the Keychain, and `Remove` deletes the typed key so the built-in one applies again. Tested with `MemoryKeyStore`s; no test reads the Keychain or reaches the network.
- [ ] The Translations sheet tells three cases apart for each service: a typed key, the built-in key only, or none. With the built-in key only, the group says `Using the built-in key`, stays usable, and the field still saves the user's own key; the words for asking for a key and for `Remove` match the case and DESIGN.md. Tested in the view model.
- [ ] The screenshot walk shows the online group with the built-in key; `Scripts/check-app.sh` passes.
- [ ] `slides-cli` still reads the key from the environment only.
- [ ] The branch's diff holds no key (the leak check is clean).
- [ ] `docs/system/online-sources.md` and `docs/system/app.md` describe what is built.

## Sub-tickets

- [ ] The scrambled file and its adapter, the layering, the sheet, the script, the pictures, the docs.

## Notes
