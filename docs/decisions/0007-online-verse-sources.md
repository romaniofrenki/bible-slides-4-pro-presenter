---
date: 2026-12-10
area: product
status: proposed
---

# 0007: Modern translations may come from an online Bible service, optional and next to the bundled ones

## Context

[0003](0003-bundled-public-domain-translations.md) rejected an online Bible API because the app has to work offline and keys and terms differ per translation. The church also wants modern translations under copyright (NIV, НРП) that can't be bundled; ProPresenter's installed Bibles (SRC-4) cover only those the church has installed. The user asked for one more source: YouVersion first, any other service later by writing only its adapter (SRC-11, SRC-12). The service's facts and guides: [research](../research/2026-12-10-youversion-api.md).

## Decision

- **Optional, next to the others.** An online service is one more source of translations, beside the bundled, installed and imported ones. Nothing works differently without it, and it is used only for a translation the user chooses from it.
- **SRC-6 still holds for every translation on the Mac.** Bundled, installed and imported translations never touch the network. An online translation needs the network while a list is planned; without it, it falls back as an unloadable translation does, with the failure's sentence.
- **Only what a list uses is fetched, and kept only in memory.** The chapters a list's references use, while the plan needs them, reused only for as long as the service's `Cache-Control` allows (an hour for YouVersion), and never written to disk by the app or the system. A translation's books and verse counts are fetched when it is chosen. No whole translation is downloaded; nothing is kept for offline use.
- **The user's own key.** Each user types the key of their own service account into the app, which keeps it in the macOS Keychain; the command-line tool reads it from the environment. No key ships with the app or sits in the repo, and the licence for each Bible is between the service and the key's holder.
- **The copyright notice goes with the text.** A translation whose licence asks for a notice carries it (from the service, never hardcoded); the app shows it with the translation and puts it on the exported presentation's last slide. Whether a licence asks for more (a line on every slide) is for the key's holder to settle.
- **One seam.** Everything a second service shares (transport, key, cache, limits, retries, errors, verse sources) is shared code; a service's own requests, answers and key header are its adapter, and only that.
- **It supersedes 0003's rejection of an online API** once accepted; the rest of [0003](0003-bundled-public-domain-translations.md) stands: what is bundled is public-domain text only, the Synodal first.

## Rejected

- **Downloading a whole translation, or a cache on disk for offline use.** The service's guides forbid bulk download and permanent storage, and copyrighted text on disk would need protecting.
- **A key built into the app.** It would be public in an open-source repo, and it would make the app's author the licence holder for every church.
- **Making `VerseSource` asynchronous.** Every planner, builder and numbering call would change; fetching a job's verses before it is built keeps them as they are.
- **Only ProPresenter's installed Bibles for modern translations (SRC-4).** It stays, but it covers only Bibles the church bought for ProPresenter, on that machine.
