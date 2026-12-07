---
status: needs-user
---

# E01-T06: Which edition of the Synodal the app bundles

Decide which edition of the Russian Synodal translation is the app's bundled text. The app bundles eBible.org's edition until you decide otherwise.

Covers: — (a choice about the bundled text; the tickets that build it are in E03)

## Acceptance

- [ ] You have chosen one of the options below, and the choice is written into [references and verses](../../designs/references-and-verses.md#open-questions).

## Sub-tickets

- [ ] Read what differs: eBible's edition and the one ProPresenter shows today are two editions of the same translation ([Synodal data](../../research/2026-12-07-synodal-data.md)). Next to ProPresenter's text, eBible's:
  - has a few more words in about 1,600 verses (the Septuagint additions, such as `И стало так.` in Genesis 1:6), and shows no brackets around added words;
  - numbers six chapters differently: `2 Кор 11:33`, `Песн 1:17` and `Ис 3:26` don't exist (their text is in the verse before), and Proverbs 13:15–26 sit one number later;
  - differs in punctuation or capitals in about 1,500 more verses.
- [ ] Choose:
  - **A. Keep eBible's edition** (what is built). Its licence and origin are clear.
  - **B. Bundle an edition that matches ProPresenter's.** It needs a public-domain source for that edition that you name or approve; ProPresenter's own copy says "Public Domain" in its metadata, but copying it out of ProPresenter is your call.
  - **C. Keep eBible's bundled, and use ProPresenter's installed Synodal as the everyday translation** once the app can read installed Bibles (SRC-4, E08-T01). Nothing is bundled from ProPresenter; the text is read on the Mac that has it.

## Notes

- Changing the edition replaces one data file (text, book names, numbering corrections) and the expected strings in the tests. No code changes.
- A typo-corrected copy of ProPresenter's edition circulates ([bible sources](../../research/2026-12-07-bible-sources.md)); its origin is unclear, so it is not an option without your say.
