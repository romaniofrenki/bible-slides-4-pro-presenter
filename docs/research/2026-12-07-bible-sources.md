---
date: 2026-12-07
kind: evidence
---

# Bible sources, versification and reference parsing

Where verse text can come from, how ProPresenter stores it, how numbering differs between translations, and what exists for parsing pasted references. Local findings come from copies of the two installed Bibles (KJ21, RST). The `.pro` format is covered elsewhere.

Spike scripts: [poc_lookup.py](../../spikes/bible-lookup/poc_lookup.py) (parses a reference, reads verses from an extracted `.sqlite3` copy, cleans RST text) and [vrs_check.py](../../spikes/bible-lookup/vrs_check.py) (the versification check below). Neither has hardcoded paths: both take the extracted SQLite files and the mapping JSON files as command-line arguments.

## The `.rvbible` format

**Legacy format (both installed Bibles)** — `confirmed`
- A plain ZIP (deflate) holding one unencrypted Core Data SQLite file plus `rvmetadata.xml`. Example: `rst-ru.rvbible` → `Russian Synodal Translation.sqlite3` (8.5 MB).
- `rvmetadata.xml` (root element spelled `RVBibleMetdata`) has `name`, `abbreviation`, `licenseType`, `license`. KJ21: `licenseType` 2 with the Deuel Enterprises credit line; RST: `licenseType` 0, "Public Domain". 0 = public domain, 2 = by permission — `likely`.
- Tables: `ZBIBLE` (name, abbreviation, language, publisher, copyright, checksum, registration name/number), `ZBOOK` (`ZBOOK_INDEX` 1–66, `ZBOOK_NAME`, `ZBOOK_TESTIMENT`, empty in RST), `ZCHAPTER` (`ZCHAPTER_NUMBER`), `ZVERSE` (`ZVERSE_NUMBER`, `ZVERSE_CONTENT`).
- Lookup joins `ZVERSE → ZCHAPTER → ZBOOK` and filters on `ZBOOK_INDEX` and `chapter*1000+verse`; see `fetch()` in the spike.
- Both have 66 books, 1,190 chapters, no deuterocanon. KJ21: 31,079 verse rows; RST: 31,166.
- The checksum and registration fields suggest ProPresenter binds Bibles to a licence — `likely`.

**New format (ProPresenter 7.3+)** — `likely`
- A ZIP holding a DBL-style folder: `metadata.xml`, `USX/*.usx`, `rvmetadata.xml`. On Windows installed under `%ProgramData%\RenewedVision\ProPresenter\Bibles\<uuid>` ([martijnlentink/propresenter-custom-bibles](https://github.com/martijnlentink/propresenter-custom-bibles), no licence; it scrapes bible.com). Not present on this Mac.
- Renewed Vision's announcement of the format change now returns 404.
- Whether purchased Bibles (NIV etc.) are encrypted — `unverified`. KJ21 (free, by permission) is not.
- A custom `.rvbible` (e.g. Ohienko) can be built and installed into ProPresenter's Bible panel; [SlowBroshka/ProPresenterBibles](https://github.com/SlowBroshka/ProPresenterBibles) ships a typo-corrected RST plus NRT/BTI (no licence; NRT/BTI copyrighted) — `likely`.

## Data quirks per translation — `confirmed`

**RST**
- Psalm superscriptions wrapped in `^^…^^`; unbalanced in 8 verses (e.g. Ps 50:1–3).
- `--` stands for an em dash (Russian typography wants ` — `).
- Quotes written as `` `текст' `` (922 times); ProPresenter shows them raw on screen.
- `[слово]` marks translator-added words (4,247 pairs); ProPresenter shows the brackets.
- `ZBOOK_INDEX` follows Protestant book order, not Synodal order.
- Romans has two `ZCHAPTER` rows numbered 14 (verses 1–23 and 24–26); KJV Rom 16:25–27 sits at RST 14:24–26. Query by chapter number, not row.
- Book names: `1. Царств` … `4. Царств` and `1. Коринфянам` (period after the digit), `Псалтирь`, `Песня Песней`, `От Иоанна`, `К Римлянам`, `Иакова`, `Откровение`.

**KJ21**
- Every verse ends with `\n`; John 3:16 starts with a stray `"`.
- `[that is, …]` glosses in 101 places.
- Micah 3:10 is missing; a bogus chapter 0 / verse 0 with empty text exists.
- Book names: `Song of Songs`, `1 Samuel`, `Revelation`.

**Other sources**
- getBible `synodal` names books `1-я Царств`, `Матфей`, `Иоанн`; getBible `ukrogienko` uses English book names and has stress accents (U+0301) in the text.
- Book names differ by source, so a book needs a canonical ID (1–66 or USFM code) separate from each translation's display name.

**Verse lengths (characters)** — KJ21: median 123, p90 211, max 533. RST: median 99, p90 172, max 348.

## ProPresenter's built-in Bible tool

How the user drives it is in [current workflow](2026-12-07-current-workflow.md); its prefs and box mapping are in [the `.pro` file format](2026-12-07-pro-file-format.md). From [Using Bibles in ProPresenter](https://support.renewedvision.com/hc/en-us/articles/360041347594-Using-Bibles-in-ProPresenter), [Multi-translation](https://support.renewedvision.com/hc/en-us/articles/360041814253) and the app's `ProPresenter.strings`:
- `Scripture Lookup` accepts short forms ("Matt 1 2 3" = Matthew 1:2-3), but only the selected translation's own book names, one passage at a time — `confirmed`.
- Slide options: `Show Verse Numbers`, `Break on New Verse`, `Display Translation`, `Preserve Font Color`, reference mode (`Verse References`, `Passage Each`, `Passage Last`, `No Reference`), `Theme`, `Import Library` — `confirmed`.
- With several translations: "With multiple translations, slides are generated by breaking on verse." It does not align verse numbers across translations (below) — `confirmed`.

## Versification

- Renewed Vision states that the multi-translation Bible tool cannot reconcile numbering differences; Russian translations keep the Psalm superscription as verse 1 ([RV support](https://support.renewedvision.com/hc/en-us/articles/20165418479635-Navigating-the-Differences-Between-Bible-Translations)) — `confirmed`.
- [nida-institute/versification](https://github.com/nida-institute/versification) (Copenhagen Alliance / UBS; data CC BY-SA 4.0, code Apache-2.0) maps each scheme to `org` (Hebrew/Greek): `eng.json` (KJV), `rsc.json` (Russian Synodal, Protestant canon), `rso.json` (Russian Orthodox), `lxx.json`, `vul.json`.
- Examples: `rsc PSA 22` = `org PSA 23` (RST Ps 22 = KJV Ps 23); `rsc PSA 9:22-39` = `org PSA 10:1-18`; RST 50:3 = KJV 51:1 (RST counts the two-verse heading); `rsc ROM 14:24-26` = `org ROM 16:25-27`.

**Mapping check** (`vrs_check.py`, 31,076 KJ21 verses, chapter 0 excluded) — `confirmed`

| Method | KJ21 verses not found in RST |
|---|---|
| Same chapter:verse | 781 |
| `eng → org → rsc` | 2 (2 Cor 13:14, Acts 19:41: RST merges them into the previous verse) |

- After mapping, 8 RST verses receive two KJ21 verses.
- 2,698 KJ21 verses (8.7%) change number: Psalms 2,413, Job 58, Numbers 51, Daniel 37, Song 30, Joshua 27, 1 Samuel 24, Ecclesiastes 20, then fewer.
- Alignment between two translations therefore has 1:1, 1:2, 2:1 and missing cases.
- getBible's Ohienko module is labelled "Orthodox" versification and its Ps 22 is "Господь — то мій Пастир" (Synodal-style Psalms). Whether it matches `rsc` or `rso` — `unverified`.

## Licensing per translation

| Translation | Status | Source | Confidence |
|---|---|---|---|
| Russian Synodal (1876) | Public domain base text; the Russian Bible Society holds rights in its 1994+ edited editions | rvmetadata; [CrossWire RusSynodal](https://www.crosswire.org/sword/modules/ModInfo.jsp?modName=RusSynodal); [Wikipedia](https://en.wikipedia.org/wiki/Russian_Synodal_Bible) | `confirmed` |
| KJ21 | © 1994 Deuel Enterprises; up to 200 verses may be quoted with the credit line or "KJ21"; bulletins and orders of service allowed. Full-text redistribution not allowed | rvmetadata; [Bible Gateway](https://www.biblegateway.com/versions/21st-Century-King-James-Version-KJ21-Bible) | `confirmed` |
| KJV (1769) | Public domain (Crown rights in the UK); CrossWire module markup is GPL | eBible, getBible | `confirmed` |
| WEB | Public domain | eBible, getBible | `confirmed` |
| Ohienko (1962 Bible / 1930 NT) | Labelled "Public Domain" by CrossWire and getBible, but the translator died in 1972 (life + 70 → ~2042) and the UBS publishes its own editions | [CrossWire UkrOgienko](https://www.crosswire.org/sword/modules/ModInfo.jsp?modName=UkrOgienko) | `unverified` |
| Kulish/Puluj (1871 NT / 1903–05) | Public domain | [eBible ukr1871](https://ebible.org/details.php?id=ukr1871) | `confirmed` |
| Biblica Open New Ukrainian Translation (NT + Ps) | CC BY-SA 4.0 | [eBible ukronpu](https://ebible.org/ukronpu/copyright.htm) | `confirmed` |
| BJU Ukrainian 1996 | © BJU, non-profit only, doctrinal conditions | [eBible ukr1996](https://ebible.org/details.php?id=ukr1996) | `confirmed` |
| NRT/НРП, СРП/RBS2, BTI, Khomenko, Turkonyak (modern Ukrainian), CUV23 | Copyrighted; available only through licensed channels (ProPresenter store, API.Bible) | publishers | `likely` |

**ProPresenter Bible terms**
- Bibles are licensed per computer and tied to a ProPresenter licence; non-PD Bibles must be purchased ([RV KB](https://support.renewedvision.com/hc/en-us/articles/360041814913)) — `confirmed`.
- App strings: "Must have a valid ProPresenter license to use purchased Bibles", "There are no available seats for this Bible for this organization" — `confirmed`.
- No published EULA clause about extracting Bible data was found — `unverified`.

## Offline sources and APIs

| Source | Relevant texts | Offline | Licence | Notes |
|---|---|---|---|---|
| Local `.rvbible` | RST, KJ21, anything the church installs | yes | per Bible | Same text and book names as ProPresenter; legacy SQLite and new USX formats |
| [getBible v2](https://api.getbible.net/v2/translations.json) ([code](https://github.com/getbible/v2) GPL-3.0) | `synodal` (PD, deuterocanon + Ps 151), `ukrogienko`, `ukranian` (Kulish NT 1871, PD), `kjv`, `web`, `asv` | yes: one JSON per translation (`synodal` 27 MB) | per-translation `distribution_license` (CrossWire origin) | HTTPS GET, no key |
| [bible-api.com](https://bible-api.com/) ([code](https://github.com/seven1m/bible_api) MIT, [data](https://github.com/seven1m/open-bibles)) | `synodal`, `kjv`, `web`, `asv`; no Ukrainian | data repo only (`rus-synodal.zefania.xml`, `eng-kjv.osis.xml`, `eng-web.usfx.xml`) | PD or free texts only | 15 requests / 30 s; English reference syntax only |
| [Bolls.life](https://github.com/Bolls-Bible/bain/blob/master/docs/API.md) (code GPL-3.0) | SYNOD, NRT, RBS2, BTI, UBIO, UKRK, HOM, NIV, ESV… | yes (`/static/translations/<X>.zip`) | hosts copyrighted texts with no visible permission | No key |
| CrossWire SWORD | RusSynodal, UkrOgienko | yes | per module | Upstream of getBible; binary format needs a SWORD reader |
| [eBible.org](https://ebible.org/download.php) | `russyn`, `ukr1871`, `ukronpu`, `ukr1996`, `eng-kjv2006`, `engwebp` | yes (USFM, VPL, SQL) | per translation | Clean USFM |
| scrollmapper/bible_databases, thiagobodruk/bible | various incl. Russian | yes | repos MIT, texts vary | Aggregators; text origin must be checked per text |
| [API.Bible](https://care.api.bible/article/369-understanding-api-bible-licensing) | licensed modern texts | no | agreement per translation; FUMS usage tracking | Needs a key; catalogue not checked |
| YouVersion / bible.com | NRT, BTI, UBIO… | no | ToS forbid scraping | No public API |

## Reference parsing libraries and alias data

| Library | Stack | Licence | Languages | Notes |
|---|---|---|---|---|
| [Bible-Passage-Reference-Parser](https://github.com/openbibleinfo/Bible-Passage-Reference-Parser) (npm `bible-passage-reference-parser` 4.0.0) | TS/JS | MIT | `ru`, `uk`, `en` builds + full build | Handles typos, cross-chapter ranges, sequences, `ff`; ~1,500 tests; active. Versification options English-centric, no Synodal |
| [Bible-Passage-Reference-Parser-Languages](https://github.com/openbibleinfo/Bible-Passage-Reference-Parser-Languages) | YAML data | MIT | `data/rus.yaml`, `data/ukr.yaml`, `book_names/*` | Alias tables; test cases in `test/rus.spec.js`, `test/ukr.spec.js` |
| [linkture](https://github.com/erykjj/linkture) (PyPI 5.6.0) | Python | MIT | ru, uk, en + 20 | Misses books without numeric prefix in free text unless tagged; misses "Song of Solomon"; JW-leaning aliases |
| pythonbible (0.15.5) | Python | MIT | en | |
| python-scriptures (3.0.0) | Python | BSD-like | en | Regex-based |
| `bibleref` | Rust | not checked | ru, uk (per search) | Not reviewed — `unverified` |
| rapidfuzz / fastest-levenshtein / fuse.js | Python / JS | MIT | n/a | Fuzzy alias matching |

Alias examples from the openbibleinfo data: John = `Евангелие от Иоанна, От Иоанна, Ин`; Psalms = `Псалтирь, Псалмы, Псалом, Псал, Пс`; Philippians = `К Филиппийцам, Фил, Флп`; Ukrainian John = `Від Івана, Йоана, Ів, Ін`; Russian ordinals `1я, 1-я, 1е, 1-е`; keywords `глава/гл`, `стих/стихи`.

**Ambiguous input** — `likely`
- `Ин` (John) vs `Иона`/`Ион` (Jonah) vs `1 Ин` (1 John); `Ис` (Isaiah) vs `Иис Нав` (Joshua); `Иак` (James) vs `Иуд` (Jude); `Флп` (Philippians) vs `Флм` (Philemon).
- English `Jud` (Jude vs Judges), `Ph` (openbibleinfo resolves `Ph 20` to Philemon); Ukrainian `Ів`/`Ін`.
- Orthodox print style `Ин 3,16` uses a comma between chapter and verse, which collides with `,` as a verse-list separator (`Мф 5:3,5,7`).
- Single-chapter books (Obadiah, Philemon, 2–3 John, Jude): `Иуд 3` means verse 3.
- A pasted reference carries the numbering of the translation it was written for: `Пс 22` in a Russian list is RST 22 = KJV 23.

## Findings that point the direction

- RST can be read from the local `.rvbible` and bundled freely; KJ21 may be displayed but not redistributed, so its only lawful source here is the user's licensed ProPresenter install — `likely`.
- KJV, WEB, Kulish and the Open New Ukrainian Translation are the safe bundled fallbacks; Ohienko's PD label is doubtful — `likely`.
- `eng → org → rsc` mapping reconciles KJ21 and RST to 2 missing verses, so two-language alignment is solvable with the nida mapping data (CC BY-SA attribution required) — `confirmed`.
- openbibleinfo's MIT alias data and test cases cover Russian and Ukrainian and are reusable from any stack; the parser itself is usable only from JS/TS and lacks Synodal versification — `confirmed`.
- No source makes translation clean-up unnecessary: RST quotes, brackets, `--` and `^^` reach ProPresenter's screen as-is — `confirmed`.
