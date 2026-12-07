# Research: verse text sources, ProPresenter network API, reference parsing, import paths

Date: 2026-12-07. Scope: everything except the `.pro` protobuf format itself, which is covered separately.

Confidence labels:
- **[verified]**: checked on this Mac, in data or code.
- **[documented]**: an official or primary source says so.
- **[inferred]**: my reasoning from evidence, not tested.
- **[unverified]**: a claim from a secondary source, or a gap.

Working copies of all inspected files are in the session scratchpad, `.../scratchpad/bible_research/`. Nothing in `~/Documents/ProPresenter` or `~/Library/Application Support/RenewedVision` was modified. Every API call was a read-only `GET` to `127.0.0.1`.

---

## 0. Key findings

1. **Installed `.rvbible` files are plain ZIPs** holding an **unencrypted Core Data SQLite** database plus `rvmetadata.xml`. Verse text can be read with `sqlite3` and no tricks. [verified] A proof-of-concept that reads a copied file works. ProPresenter also has a newer Bible format (a DBL bundle: `metadata.xml` + USX). The two installed Bibles use the legacy SQLite format.
2. **ProPresenter's built-in Bible tool already does much of what the user wants**: two translations, a theme with named text boxes per translation, group named by the passage, per-verse slide labels, and "Save to Playlist". It works **one passage at a time** and **cannot align verse numbers** across translations. Two translations force "Break on New Verse". The user's own `Test` presentation shows this output; details in §3.4.
3. **The network API (v1) cannot create or import presentations, and has no Bible endpoints.** It can read libraries, presentations (groups, colors, slide text), themes (names and UUIDs only, no text boxes) and thumbnails. It can also rewrite a playlist's contents (`PUT /v1/playlist/{id}`). [documented + verified] The API is enabled here on **port 58098** and answers **without authentication**.
4. **Verse numbering differs between KJV-style and Synodal Bibles (RST), mostly in Psalms.** I mapped every KJ21 verse to RST using the Copenhagen Alliance/UBS mappings (`eng.json` → `org` → `rsc.json`). Missing verses dropped from **781 to 2**, and **8.7%** of KJ21 verses change number. [verified] The two-language mode needs this mapping.
5. **Verse sources**: RST (Synodal 1876) is public domain. KJ21 is © Deuel Enterprises, used by permission. For Ukrainian, Ohienko is labeled "Public Domain" by CrossWire and getBible, but that label is doubtful (§2.3). getBible offers whole-translation JSON downloads for offline use (`synodal`, `ukrogienko`, `kjv`, `web`).
6. **Reference parsing**: the best existing option is openbibleinfo's *Bible Passage Reference Parser* (MIT, TypeScript), which has `ru` and `uk` builds. Its alias data (MIT YAML) can be reused even if we write our own parser.

---

## 1. The `.rvbible` format

### 1.1 Container and schema [verified]

```
kjv21-en.rvbible  (Zip, deflate)
 ├─ 21st Century King James Version.sqlite3   (5.9 MB, file date 2008)
 └─ rvmetadata.xml
rst-ru.rvbible    (Zip, deflate)
 ├─ Russian Synodal Translation.sqlite3       (8.5 MB, file date 2011)
 └─ rvmetadata.xml
```

`rvmetadata.xml` (the root element really is spelled `RVBibleMetdata`):

| field | KJ21 | RST |
|---|---|---|
| name | 21st Century King James Version | Russian Synodal Translation |
| abbreviation | KJ21 | RST |
| licenseType | **2** | **0** |
| license | "Scripture quotations taken from the 21st Century King James Version®, copyright © 1994. Used by permission of Deuel Enterprises, Inc., Gary, SD 57237. All rights reserved." | "Public Domain" |

`licenseType` 0 appears to mean public domain and 2 appears to mean licensed or by permission. [inferred]

The SQLite file is a standard Core Data store:

```sql
ZBIBLE  (ZBIBLE_NAME, ZBIBLE_ABBREVIATION, ZBIBLE_LANGUAGE, ZBIBLE_PUBLISHER, ZBIBLE_COPYRIGHT,
         ZBIBLE_CHECKSUM, ZBIBLE_REGISTRATION_NAME, ZBIBLE_REGISTRATION_NUMBER)
ZBOOK   (Z_PK, ZTOBIBLE, ZBOOK_INDEX 1..66, ZBOOK_TESTIMENT 'old'/'new' (empty in RST), ZBOOK_NAME)
ZCHAPTER(Z_PK, ZTOBOOK, ZCHAPTER_NUMBER)
ZVERSE  (Z_PK, ZTOCHAPTER, ZVERSE_NUMBER, ZVERSE_CONTENT)
```

Lookup query (the same one the PoC uses):

```sql
SELECT b.ZBOOK_NAME, c.ZCHAPTER_NUMBER, v.ZVERSE_NUMBER, v.ZVERSE_CONTENT
FROM ZVERSE v JOIN ZCHAPTER c ON v.ZTOCHAPTER=c.Z_PK JOIN ZBOOK b ON c.ZTOBOOK=b.Z_PK
WHERE b.ZBOOK_INDEX=? AND c.ZCHAPTER_NUMBER*1000+v.ZVERSE_NUMBER BETWEEN ? AND ?
ORDER BY c.ZCHAPTER_NUMBER, v.ZVERSE_NUMBER;
```

Counts: both files have 66 books and 1,190 chapters. KJ21 has 31,079 verses and RST has 31,166. Neither includes the deuterocanonical books.

PoC: `scratchpad/bible_research/scripts/poc_lookup.py`, which I wrote myself. It parses `Ин 3:16–18; Пс 22:1-2; Притч. 9:4; 1 Кор 13:4-5; Рим 14:25-15:1` and returns the correct RST text.

### 1.2 Data quirks the app must handle [verified]

**RST:**
- Psalm superscriptions are wrapped in `^^…^^`, e.g. `^^Псалом Давида.^^ Господь--Пастырь мой`. In 8 verses the markers are unbalanced, e.g. Ps 50:1–3. ProPresenter appears to render these as styled text.
- `--` stands for an em dash. Russian typography needs " — " with spaces.
- Quotes are written as `` `текст' `` (backtick plus apostrophe), 922 occurrences. ProPresenter shows them raw; the live API output contains `` `кто неразумен… ' ``. Convert them to «…».
- `[слово]` marks words added by the translators (italic in print), 4,247 pairs. ProPresenter shows the brackets. Offer an option to keep, strip, or italicize them.
- Book order in `ZBOOK_INDEX` is the Protestant order (James after Hebrews), not the Synodal order (Catholic epistles after Acts).
- Romans has **two `ZCHAPTER` rows numbered 14**: one with verses 1–23 and one with 24–26. 16:25–27 (KJV) sits at RST 14:24–26, the Synodal convention. Query by chapter number, not by row.
- Micah follows KJV numbering for 5:1, consistent with the `rsc` mapping.

**KJ21:**
- Every verse ends with `\n`. One verse starts with a stray `"` (John 3:16 begins `"For God…`).
- `[that is, …]` glosses appear in 101 places.
- Micah 3:10 is **missing**, and a bogus chapter 0 / verse 0 exists with empty text. Treat this as a data bug in that file.

**Verse lengths** (useful for slide fitting): KJ21 has a median of 123 characters, 90th percentile 211, maximum 533. RST has a median of 99, 90th percentile 172, maximum 348.

### 1.3 Book names per translation [verified]

The book names stored in the files are exactly what ProPresenter's search box wants (hence "must match 100%"):
- **KJ21**: Genesis … `Song of Songs` … `1 Samuel` … `Revelation`.
- **RST**: `Бытие`, `Иисус Навин`, `1. Царств`…`4. Царств` (with a **period after the digit**), `1. Паралипоменон`, `Псалтирь`, `Песня Песней`, `От Матфея`, `От Иоанна`, `К Римлянам`, `1. Коринфянам`, `Иакова`, `1. Петра`, `1. Иоанна`, `Иуды`, `Откровение`.

Other sources name books differently. getBible `synodal` uses `1-я Царств`, `Матфей`, `Иоанн`. getBible `ukrogienko` uses **English** book names. The app therefore needs its own canonical book ID (USFM/OSIS code or index 1–66), a display name per translation, and a separate alias table for input.

### 1.4 Newer Bible format (7.3+) [documented by third parties; not on this Mac]

Renewed Vision says Bible files changed format in ProPresenter 7.3, and newer Bibles need 7.3 or later ([RV support](https://support.renewedvision.com/hc/en-us/articles/360058815473-New-and-Updated-Bibles-in-ProPresenter-7-3); the page now returns 404 but appears in search results). Community tooling shows the new `.rvbible` is a ZIP holding a **DBL-style folder: `metadata.xml` + `USX/*.usx` + `rvmetadata.xml`**. On Windows the folders sit under `%ProgramData%\RenewedVision\ProPresenter\Bibles\<uuid>` ([martijnlentink/propresenter-custom-bibles](https://github.com/martijnlentink/propresenter-custom-bibles)). If the church installs a newer Bible, the reader needs a USX path as well. Whether purchased Bibles (NIV and the like) are encrypted is **[unverified]**. The KJ21 here is a free, by-permission Bible and is not encrypted. The `ZBIBLE_CHECKSUM` and registration fields suggest ProPresenter does some licence binding.

Side note: the same repos show that you can **install a custom Bible (e.g. Ohienko) into ProPresenter's own Bible panel** by building an `.rvbible`. [SlowBroshka/ProPresenterBibles](https://github.com/SlowBroshka/ProPresenterBibles) ships a typo-corrected RST and NRT/BTI `.rvbible` files for ProPresenter 7. NRT and BTI are copyrighted, so be careful. Neither repo has a licence file.

### 1.5 Versification: KJV-style vs Russian Synodal [verified + documented]

Renewed Vision says plainly that the multi-translation Bible tool **cannot reconcile numbering differences**. "Russian translations kept [the Psalm superscription] as verse 1", and the support article advises building such slides in advance ([RV: Navigating the Differences Between Bible Translations](https://support.renewedvision.com/hc/en-us/articles/20165418479635-Navigating-the-Differences-Between-Bible-Translations)).

The [Copenhagen Alliance / UBS versification mappings](https://github.com/nida-institute/versification) (data CC BY-SA 4.0, code Apache-2.0) provide `eng.json` (English/KJV), `rsc.json` (Russian Synodal, Protestant canon), `rso.json` (Russian Orthodox), `org.json`, `lxx.json` and `vul.json`. Each file maps its own references to `org` (Hebrew/Greek original). Examples:
- `rsc PSA 22:0-6 → org PSA 23:0-6`, so RST Ps 22 = KJV Ps 23.
- `rsc PSA 9:22-39 → org PSA 10:1-18`, so RST Ps 9 contains KJV Ps 9 and 10.
- `rsc PSA 50:0-21 → org PSA 51:0-21` while `eng PSA 51:1-19 → org PSA 51:3-21`. RST 50:3 = KJV 51:1 because RST counts the two-verse heading.
- `rsc ROM 14:24-26 → org ROM 16:25-27`.

**Empirical check** (`scripts/vrs_check.py`): for all 31,076 KJ21 verses I looked up the same-numbered verse in RST, then the mapped verse.

| method | KJ21 refs not found in RST |
|---|---|
| same numbers | 781 |
| eng → org → rsc mapping | **2** (2 Cor 13:14, Acts 19:41; RST merges these into the previous verse) |

After mapping, 8 RST verses each receive two KJ21 verses (merges). **2,698 KJ21 verses (8.7%) change number**: 2,413 in Psalms, then Job 58, Numbers 51, Daniel 37, Song 30, Joshua 27, 1 Samuel 24, Ecclesiastes 20 and so on.

**Design consequences:**
- A pasted reference has a versification context, which depends on the language or translation it was written for. "Пс 22" in a Russian list means RST 22, which is KJV 23.
- In two-language mode, iterate over the *primary* translation's verses and map each to the secondary one. Expect 1:2, 2:1 and missing cases.
- The group label should show each translation's own reference: e.g. "Псалом 22:1-3" on the Russian line and "Psalm 23:1-3" on the English line. The `Test` presentation shows the user's theme already has a separate reference box per language.
- getBible's Ohienko module is labelled versification "Orthodox", and its Psalm 22 is "Господь — то мій Пастир", so it follows Synodal-style Psalm numbering. Its exact scheme (rsc vs rso) still needs checking.

---

## 2. Verse text sources

### 2.1 Which translations the church probably needs [inferred from the user's setup]

- Russian: **RST/Synodal** is installed and in use. The live API shows `Числа 7:12-14` and `Притчи 9:1-6` slides in RST.
- English: **KJ21** is installed and used as the second language. The theme's text boxes for it are named `bibleVerse_de`/`reference_de`; the `de` suffix is probably a leftover from a German setup and is **not an assumption that German is needed**.
- Ukrainian: likely, but nothing on the Mac shows it. Candidates are **Ohienko (UBIO)**, Kulish/Puluj 1903, Khomenko 1963, and modern UBS/Turkonyak translations. **Ask the user.**
- Modern Russian (NRT/НРП, СРП/RBS2, BTI): possible. All are copyrighted.

### 2.2 Options compared

| Source | Translations relevant here | Offline? | Access | Licence of the service/data | Notes |
|---|---|---|---|---|---|
| **Local ProPresenter `.rvbible`** | RST, KJ21, plus anything the church installs | yes | read a ZIP/SQLite copy | Each Bible carries its own terms; RV licenses Bibles per computer and per ProPresenter licence | Same text and book names as ProPresenter itself. Best for consistency. Must handle the legacy SQLite and the new USX format. |
| **getBible v2** ([api.getbible.net](https://api.getbible.net/v2/translations.json), [code](https://github.com/getbible/v2) GPL-3.0) | `synodal` (PD, Synodal versification, includes deuterocanon and Ps 151), `ukrogienko` (labelled PD, "Orthodox" versification, text has stress accents U+0301), `ukranian` (Kulish NT 1871, PD), `kjv` (GPL), `web` (PD), `asv`… | **yes**: whole translation as one JSON file (synodal 27 MB) | HTTPS GET, no key | per-translation `distribution_license` field (CrossWire origin) | Easiest offline bundle. Strip `́` from Ohienko. Book names in `ukrogienko` are English. |
| **bible-api.com** ([site](https://bible-api.com/), [code MIT](https://github.com/seven1m/bible_api), [data](https://github.com/seven1m/open-bibles)) | `synodal`, `kjv`, `web`, `asv`… **no Ukrainian** | no (data repo yes: `rus-synodal.zefania.xml`) | GET `/{ref}?translation=` | PD or free only | Rate limit 15 req / 30 s. Simple English reference syntax only. |
| **Bolls.life** ([API docs](https://github.com/Bolls-Bible/bain/blob/master/docs/API.md), code GPL-3.0) | SYNOD, NRT, RBS2, BTI, UBIO (Ohienko), UKRK, HOM, CUV23, plus NIV/ESV/NKJV… | yes (`/static/translations/<X>.zip`) | GET, no key | **Hosts many copyrighted texts with no visible permission** | Data is convenient, but do **not** use it for copyrighted translations. Use only for PD ones, and better to get those from CrossWire/getBible. |
| **CrossWire SWORD modules** ([RusSynodal](https://www.crosswire.org/sword/modules/ModInfo.jsp?modName=RusSynodal), [UkrOgienko](https://www.crosswire.org/sword/modules/ModInfo.jsp?modName=UkrOgienko)) | RusSynodal (PD), UkrOgienko (labelled PD) | yes | module download | per module | Upstream for getBible. The binary format needs a SWORD reader; getBible JSON is easier. |
| **eBible.org** ([downloads](https://ebible.org/download.php)) | `russyn` (Synodal), `ukr1871` (Kulish, PD), `ukr1996` (BJU © non-profit only), `ukronpu` (Biblica Open NUT NT+Ps, **CC BY-SA 4.0**), `eng-kjv2006`, `engwebp` | yes (USFM, VPL, SQL) | download | per translation | High-quality USFM. Good for WEB/KJV. |
| **scrollmapper/bible_databases**, **thiagobodruk/bible** (MIT repos) | various incl. Russian | yes | git/data | repo MIT, texts vary | Secondary aggregators; check each text's origin. |
| **API.Bible** ([licensing](https://care.api.bible/article/369-understanding-api-bible-licensing)) | many licensed texts (catalog needs a key) | **no**: licence agreement per translation, FUMS usage tracking | key | Non-commercial or commercial agreement | The legal route to copyrighted modern translations, but online-only and heavier. Catalog not checked (needs a key). |
| **YouVersion/bible.com** | NRT, BTI, UBIO… | no | no public API | ToS forbid scraping | `propresenter-custom-bibles` scrapes it, which is **not acceptable**. |

### 2.3 Licensing table

| Translation | Status | Source | Confidence | Implication for this app |
|---|---|---|---|---|
| **Russian Synodal (1876)** | Public domain (base text). The Russian Bible Society holds rights in its 1994+ checked editions and typography. | rvmetadata "Public Domain"; [CrossWire](https://www.crosswire.org/sword/modules/ModInfo.jsp?modName=RusSynodal); getBible; [Wikipedia](https://en.wikipedia.org/wiki/Russian_Synodal_Bible) | high (base text) | Fine to bundle and display. |
| **KJ21** (21st Century KJV) | © 1994 Deuel Enterprises. Up to 200 verses may be quoted without written permission if the credit line or "KJ21" designation is shown. Bulletins, orders of service and posters are explicitly allowed. | rvmetadata; [Bible Gateway KJ21 page](https://www.biblegateway.com/versions/21st-Century-King-James-Version-KJ21-Bible) | high | Projecting verses in a service is fine. **Do not bundle or redistribute the full text.** Read it only from the user's licensed ProPresenter install on that machine. |
| **KJV (1769)** | Public domain (except Crown rights in the UK) | getBible says GPL for the CrossWire module markup; eBible; open-bibles | high | Safe PD English fallback. |
| **WEB** | Public domain | eBible, getBible | high | Modern-English PD fallback. |
| **Ohienko (Огієнко), 1962 Bible / 1930 NT** | **Labelled "Public Domain"** by CrossWire and getBible. However, Ohienko died in 1972, so under life + 70 rules it would still be in copyright until about 2042, and the UBS publishes its own editions. | [CrossWire UkrOgienko](https://www.crosswire.org/sword/modules/ModInfo.jsp?modName=UkrOgienko); getBible | **low–medium** | Fine to display in church (that is how it is used everywhere). Treat bundling as a risk. Prefer reading from an installed source, or ask the user and the UBS. |
| Kulish/Puluj (1903/1905) | Public domain | [eBible ukr1871](https://ebible.org/details.php?id=ukr1871) | high | Safe Ukrainian PD fallback, though archaic. |
| Biblica Open New Ukrainian Translation (NT+Ps) | CC BY-SA 4.0 | [eBible ukronpu](https://ebible.org/ukronpu/copyright.htm) | high | Bundling allowed with attribution and share-alike. |
| BJU Ukrainian 1996 | © BJU, non-profit only, with doctrinal conditions | [eBible ukr1996](https://ebible.org/details.php?id=ukr1996) | high | Avoid. |
| NRT/НРП (Biblica), СРП/RBS2, BTI (Kulakov), Khomenko, Turkonyak, CUV23 | Copyrighted | publishers | high | Only via licensed channels: the ProPresenter store or API.Bible. |

**ProPresenter / Renewed Vision Bible terms** [documented in part, EULA **unverified**]:
- Bibles are tied to a ProPresenter licence and licensed per computer.
- Public-domain Bibles need no licence. Non-PD ones must be purchased ([RV KB](https://support.renewedvision.com/hc/en-us/articles/360041814913)).
- ProPresenter's own strings say "Must have a valid ProPresenter license to use purchased Bibles" and "There are no available seats for this Bible for this organization" [verified, app strings].
- I found no published ProPresenter EULA clause about extracting Bible data. The ProContent EULA forbids reverse engineering of *that* software.

**Assessment** [inferred]: reading RST (PD) from the local file is fine. Reading KJ21 or purchased Bibles on the same licensed Mac, only to build slides the church would otherwise build by hand in ProPresenter, is a grey area but low-risk in practice. Shipping that text inside the app, or syncing it to other machines, is not acceptable. Design the verse source as a plug-in: **(a) local ProPresenter Bible reader, (b) bundled PD datasets, (c) user-supplied file**. Show each translation's copyright line in the UI and offer it on slides.

---

## 3. ProPresenter network API

### 3.1 Local instance [verified]

From `~/Library/Preferences/com.renewedvision.propresenter.plist`, read from a copy:
- `networkEnabled = true`, `networkPort = 58098`
- `remoteControlEnabled`, `proRemoteEnabled`, `stageEnabled` are also on. Their passwords are stored in the plist in clear text and are deliberately not reproduced here.

The installed app is `ProPresenter 14.20.03.app`, but its bundle reports `CFBundleShortVersionString 21.2`. `GET /version` returns:

```json
{"name":"MBP-SHRD-3","platform":"mac","os_version":"27.2.1","host_description":"ProPresenter 21.2","api_version":"v1"}
```

The user calls it "ProPresenter 7". The current product is still ProPresenter 7, now on year-style version numbers, and the API is `v1`.

**No authentication** was needed for any GET. Anyone on the LAN can read *and trigger* things. Worth noting for the architecture and security sections.

Safe read-only calls I made:
- `/version`
- `/v1/libraries` returned 4: LifePointYouth, LifePoint, youth_conf, Другое (the Bible import library).
- `/v1/library/{uuid}` lists presentations.
- `/v1/playlists`, `/v1/groups` (global groups with colors), `/v1/themes`, `/v1/theme/{name}/slides/{uuid}`, `/v1/presentation/active`, `/v1/presentation/{uuid}`, `/v1/presentation/focused`, `/v1/status/layers`, `/v1/status/slide`, `/v1/looks`, `/v1/macros`.

### 3.2 What the API can do ([OpenAPI spec](https://openapi.propresenter.com/), raw spec at `https://openapi.propresenter.com/swagger.json`, 232 operations) [documented]

| Area | Read | Write |
|---|---|---|
| Libraries | `GET /v1/libraries`, `GET /v1/library/{id}` (names, UUIDs) | none |
| Presentations | `GET /v1/presentation/{uuid}`, `/active`, `/focused`: groups (name, color RGBA, uuid), slides (text, label, notes, enabled, size); `GET …/{uuid}/thumbnail/{index}` | **none**: no create, import, upload, edit or delete |
| Playlists | `GET /v1/playlists`, `GET /v1/playlist/{id}` | `POST /v1/playlists` (create), `PUT /v1/playlist/{id}` (**set contents**: items reference existing presentations by UUID, plus headers with color) |
| Themes | `GET /v1/themes` (group > theme > slides: name, uuid, size, background) | `PUT /v1/theme/{id}/slides/{slide}` (details only; **text boxes are not exposed**) |
| Groups | `GET /v1/groups` (global group list and colors) | none |
| Bible | **nothing** | **nothing** |
| Other | messages, props, looks, macros, timers, stage, clear groups, media/audio playlists, capture, transport | create/update/delete exist for messages, looks, macros, props, timers, clear groups |

**Caution: many `GET` endpoints have side effects.** Anything ending in `/trigger`, `/focus`, `/clear`, `/{operation}`, plus `/v1/find_my_mouse` and `/v1/timer/{id}/{operation}`, changes something on screen or in the UI. The app must whitelist only pure reads.

**Conclusion:** the API cannot create or import a presentation, and it has no Bible text lookup. Useful roles for it in our app:
1. Discovery: list libraries, playlists and theme names for pickers.
2. **Verification after import**: re-read our presentation's groups, colors and labels.
3. **Preview via ProPresenter's own renderer** using the thumbnail endpoints, once the file is in a library.
4. Optionally, with the user's consent, add the imported presentation to a playlist with `PUT /v1/playlist/{id}`, which replaces the whole item list.

The theme's text-box names must come from the `.proTheme`/Theme files on disk, which the `.pro` research covers.

### 3.3 Example: the user's own Bible output read via the API [verified]

The active presentation `Test` (`~/Documents/ProPresenter/Libraries/Другое/Test.pro`) contains ProPresenter-generated Bible groups:

```
GROUP 'Числа 7:12-14'  color(0,0.47,0.8)      2 slides; label 'Числа 7:12-14'; text 'Числа 7:12-14\r12В первый день … 13приношение … блюдо'
                                               → slide 2 continues verse 13 mid-verse (ProPresenter splits long text when break-on-verse is off)
GROUP 'Притчи 9:1-6'   color(0.8,0.16,0.55)   6 slides; labels 'Притчи 9:1'…'Притчи 9:6'; reference 'Притчи 9:1-6' (passage each) and verse numbers inline ('1Премудрость…')
GROUP 'Притчи 9:1-6'   color(0.14,0.70,0.30)  two-language: text 'RU verse\rПритчи 9:1-6\rEN verse\rProverbs …' (4 boxes)
GROUP 'Притчи 9:1-6'   color(0.6,0.56,0.12)   two-language with verses 1+2 merged on slide 1 (edited by hand)
```

This confirms several points:
- **Group name = passage reference**, and each slide's label is a per-verse reference.
- The user recolors groups by hand.
- ProPresenter splits a single verse across slides when it is too long.
- Raw `` ` `` quotes reach the screen.

### 3.4 ProPresenter's built-in Bible tool: benchmark and alternative

Sources: [Using Bibles in ProPresenter](https://support.renewedvision.com/hc/en-us/articles/360041347594-Using-Bibles-in-ProPresenter), [Multi-translation](https://support.renewedvision.com/hc/en-us/articles/360041814253), [blog/tutorial](https://renewedvision.com/tutorials/using-bibles-and-multi-translation-scripture-in-propresenter-7), and the app's `ProPresenter.strings` [verified].

- **Input**: "Scripture Lookup" box. Short names are recognised ("Matt 1 2 3" means Matthew 1:2-3), but only for the book names of the selected translation (see the user's complaint). There is also book/chapter grid browsing and keyword search. **One passage at a time.**
- **Translations**: a primary translation plus "+" for more. Each translation maps to a scripture text box and a reference text box of the chosen theme slide, with the option "Reference: With Verse". The user's prefs (`BibleSearchTranslations`) contain:
  `RST → bibleVerse_main / reference_main`, `KJ21 → bibleVerse_de / reference_de`.
  The theme is "Basic theme" › slide **"BibleVerses Double Lang"** (uuid `A56D4512-…`). Other Bible slides are "BibleVerses Regular", "BibleVerses ReferenceOnTop" and "BibleVerse4Live".
- **Slide Options** (exact labels):
  - "Show Verse Numbers" (superscript numbers)
  - "Break on New Verse"
  - "Display Translation" (appends the abbreviation to the reference)
  - "Preserve Font Color" (red letters)
  - Reference mode: "Verse References" (only with break on verse), "Passage Each", "Passage Last", "No Reference"
  - "Theme"
  - "Import Library"

  User's current values: show verse numbers on, break on verse on, `bibleReferenceDisplayOption = 2` (mapping to a label not verified), import library "Другое".
- **Multiple translations force "Break On New Verse"**. The app's message: "With multiple translations, slides are generated by breaking on verse." So ProPresenter has **no "join if it fits" mode for two languages**, which is exactly the user's flow 2.2.
- **Output**: "Save As…" gives "Save As Presentation", "Copy to Selected Presentation" or "Save to Playlist". In live use there are "Previous Verse"/"Next Verse" buttons, which cross chapter boundaries.
- **Gaps our app fills**:
  - pasting a list of references
  - tolerant book names
  - verse-number alignment across translations
  - fit-based joining for two languages
  - "join one-liners"
  - manual per-verse break control
  - preset group colors
  - one combined presentation with one group per reference

---

## 4. Reference parsing

### 4.1 Candidates

| Library | Lang | Licence | ru/uk/en | Notes |
|---|---|---|---|---|
| **openbibleinfo [Bible-Passage-Reference-Parser](https://github.com/openbibleinfo/Bible-Passage-Reference-Parser)** (npm `bible-passage-reference-parser` 4.0.0) | TypeScript/JS | MIT | **`ru`, `uk`, `en`** builds plus a "full" multi-language build | Most mature option. Designed to handle typos and ambiguity (e.g. `Ph 20` resolves to Philemon), ranges across chapters, `ff`, sequences, `osis_and_indices()`. Versification options are English-centric (`kjv`, `nab`, `vulgate`, …) with **no Synodal system**; translations can be added with `add_translations()`. Active (pushed 2026-12-04). ~1,500 tests. |
| openbibleinfo [Languages repo](https://github.com/openbibleinfo/Bible-Passage-Reference-Parser-Languages) | data (YAML) + JS | MIT | `data/rus.yaml`, `data/ukr.yaml`, `book_names/*/rus|ukr.yaml` | **Alias tables** usable from any stack. Examples: John = `Евангелие от Иоанна, От Иоанна, Ин`; Ps = `Псалтирь, Псалмы, Псалом, Псал, Пс`; Phil = `К Филиппийцам, Фил, Флп`; Ukrainian John = `Від Івана, Йоана, Ів, Ін`… Russian ordinals `1я, 1-я, 1е, 1-е`; keywords `глава/гл`, `стих/стихи`. |
| [linkture](https://github.com/erykjj/linkture) (PyPI 5.6.0) | Python | MIT | Russian, Ukrainian, English (+20) | Extract, validate, rewrite, translate book names. Bundled SQLite of names. **Limitations**: books without a numeric prefix are not found in free text unless tagged `{{…}}`, and "Song of Solomon" is missed. Alias set leans towards JW naming. |
| pythonbible (PyPI 0.15.5) | Python | MIT | English only | Good English parser and normaliser. |
| python-scriptures (PyPI 3.0.0) | Python | BSD-like | English only | Regex-based. |
| `bibleref` (Rust crate) | Rust | see crate | ru, uk built in (per search) | Not reviewed in depth. |
| rapidfuzz | Python/C++ | MIT | n/a | Fuzzy matching (Damerau-Levenshtein, token ratios) for book aliases. JS equivalent: `fastest-levenshtein`/`fuse.js`. |

### 4.2 Recommended approach [inferred]

Writing our own small parser on top of alias data is realistic and keeps full control over Synodal specifics. The openbibleinfo parser is the "buy" option if the stack is JS/TS.

1. **Normalise**:
   - NFC; strip U+0301 stress marks; lowercase; `ё→е`; Ukrainian `’ ' ʼ` → `'`.
   - All dashes (`- ‐ ‑ ‒ – — ―`) → `-`.
   - Russian decimal-comma style `Ин 3,16` (common in Orthodox printing): treat `,` after a chapter as `:` when no `:` is present. Ambiguous; confirm with the user.
   - Collapse spaces; `1-е/1-я/1./I/1` → `1`.
   - Strip a trailing `.` after an abbreviation.
2. **Split** the list on newlines and `;`. A `,` inside one reference means a verse list (`Мф 5:3,5,7`). Carry the book and chapter context forward (`Ин 3:16; 4:1` means John 4:1).
3. **Grammar** per item: `BOOK CH`, `BOOK CH:V`, `BOOK CH:V-V`, `BOOK CH:V-CH:V`, `BOOK CH-CH`, `BOOK CH:V,V,V-V`, plus optional `гл.`/`ст.`/`chapter`/`verse` keywords. Single-chapter books (Obadiah, Philemon, 2–3 John, Jude): `Иуд 3` means verse 3.
4. **Book resolution**:
   - exact alias, then prefix-unique, then fuzzy with a distance threshold, then **ask the user to confirm** (the user's own idea).
   - Known collisions: `Ин` (John) vs `Иона`/`Ион` (Jonah) vs `1 Ин` (1 John); `Ис` (Isaiah) vs `Иис Нав` (Joshua); `Иак` (James) vs `Иуд` (Jude); `Флп` (Philippians) vs `Флм` (Philemon); English `Jud` (Jude vs Judges), `Ph`; Ukrainian `Ів`/`Ін`.
5. **Validate** against the actual chapter and verse counts of the chosen translation. Keep openbibleinfo's heuristics: `Евр 13-15` probably means `13:15`, and an over-long range end gets clamped.
6. **Versification**: interpret the reference in the numbering of the translation it was written for. A Russian list uses RST/Synodal numbering. Convert through `org` for the second language (§1.5).
7. **Output** a canonical structure, e.g. a list of `(bookId, chapter, verse)` spans, plus a display label rendered per translation with that translation's own book name (e.g. "От Иоанна 3:16–18" / "John 3:16–18").
8. **Tests**: port the cases in openbibleinfo's `test/rus.spec.js` and `test/ukr.spec.js` (MIT) as fixtures.

---

## 5. Import paths into ProPresenter other than a raw `.pro`

What ProPresenter accepts: `Info.plist` document types [verified] and `ProPresenter.strings` labels [verified]. Support pages for text import are behind a login, so text-import behaviour comes from labels and community guides.

| Path | How | Themes (2/4 named text boxes) | Groups / names / colors | Verdict |
|---|---|---|---|---|
| **`.pro`** (protobuf) | write into a library folder or File > Import | **yes** (the slide carries its theme elements) | **yes** | Main path (other research track). |
| **`.proBundle`** (ZIP of `.pro` plus media) | File > Import or double-click; "All presentations have been imported into the library '%@'" | yes | yes | Good delivery format: one file the user double-clicks. Same content work as `.pro`. |
| `.proPlaylist` | import | yes | yes | Could deliver a playlist wrapping our presentation. |
| `.proTheme` | import | n/a | n/a | Only needed for the "import themes" idea. |
| **Legacy `.pro6`/`.pro6x`, `.pro5`, `.pro4`** (XML-based) | ProPresenter upgrades them on import ("This document (%@) failed to upgrade during import…") | **no ProPresenter 7 theme link** (ProPresenter 6 templates, RTF text) [inferred] | ProPresenter 6 XML has `RVSlideGrouping name/color` [inferred, medium] | Fallback only. Documented in the community, but the theme mapping is lost. |
| **Text import**: "Text from Clipboard…" and text files (.txt, .rtf, .doc/.docx) | options: **Theme**, **Size**, "Slides delimited by" = "Paragraph Break" / "Line Break" / custom marker, "delimiters per slide", **Destination: Library / Playlist** ([community guide](https://hillsong.com/sweden/creative-lyrics)) | theme applied, but text goes into **one** text box [inferred] | group detection from header lines **[unverified]**; colors no | Cannot fill 2 or 4 boxes. Not suitable for two languages. |
| **PowerPoint**: "PowerPoint as Presentation…" (new native importer, beta, "without having to have PowerPoint installed"), "…as Images", "…as Objects and Text" (needs PowerPoint 2016+) | File > Import > PowerPoint | **no** (objects get copied, not linked to a ProPresenter theme) | no groups | Not suitable. |
| SongSelect / MultiTracks / Planning Center | online song services | n/a | n/a | Not relevant to scripture. |
| ProPresenter Bible tool ("Copy to Selected Presentation") | manual, one passage at a time | yes | auto group name only | Today's manual baseline. |
| Network API | none (§3) | none | read-only | Use only to verify, preview and add to a playlist. |

Does ProPresenter pick up a `.pro` dropped straight into `~/Documents/ProPresenter/Libraries/<lib>/` without File > Import? **[unverified]**. The `.pro` track should test this. Importing a `.proBundle` is the documented, safe route.

---

## 6. Third-party repos and packages worth installing later (ask the user first)

| # | Repo / package | Why | Licence | Risk |
|---|---|---|---|---|
| 1 | `bible-passage-reference-parser` (npm) / [openbibleinfo/Bible-Passage-Reference-Parser](https://github.com/openbibleinfo/Bible-Passage-Reference-Parser) | Robust, well-tested parser with `ru`/`uk`/`en` builds, if the stack is JS/TS | MIT | Low. No Synodal versification, so map it ourselves. |
| 2 | [openbibleinfo/Bible-Passage-Reference-Parser-Languages](https://github.com/openbibleinfo/Bible-Passage-Reference-Parser-Languages), data files only | Russian and Ukrainian alias tables and test cases for our own parser | MIT | Data only, nothing to run. |
| 3 | [nida-institute/versification](https://github.com/nida-institute/versification), `standard-mappings/*.json` | eng/rsc/rso/org mappings; already shown to reconcile KJ21↔RST down to 2 verses | data CC BY-SA 4.0 | Attribution and share-alike on the mapping data. |
| 4 | getBible v2 JSON downloads (`synodal`, `ukrogienko`, `kjv`, `web`) | Offline PD verse text, including Ukrainian | per translation | Ohienko PD status doubtful (§2.3). |
| 5 | [seven1m/open-bibles](https://github.com/seven1m/open-bibles) (`rus-synodal.zefania.xml`, `eng-kjv.osis.xml`, `eng-web.usfx.xml`) | Second PD source for cross-checking text | PD/free texts | none |
| 6 | eBible.org USFM (`engwebp`, `eng-kjv2006`, `ukr1871`, `ukronpu`) | Clean USFM for WEB/KJV/Kulish/Open NUT | PD / CC BY-SA | none |
| 7 | `rapidfuzz` (PyPI) or `fastest-levenshtein`/`fuse.js` (npm) | Fuzzy book-name matching | MIT | none |
| 8 | [erykjj/linkture](https://github.com/erykjj/linkture) | Alternative Python parser with ru/uk, if the stack is Python | MIT | JW-leaning alias set and known gaps. |
| 9 | [martijnlentink/propresenter-custom-bibles](https://github.com/martijnlentink/propresenter-custom-bibles) | **Reference only**: how to build a new-format `.rvbible` (e.g. to put Ohienko into ProPresenter's own Bible panel) | **no licence** | Do not run: it scrapes bible.com. |
| 10 | [SlowBroshka/ProPresenterBibles](https://github.com/SlowBroshka/ProPresenterBibles) | Typo-corrected RST `.rvbible`, plus NRT/BTI | **no licence**; NRT/BTI copyrighted | Only the RST fixes are of interest. |
| 11 | [greyshirtguy/ProPresenter7-Proto](https://github.com/greyshirtguy/ProPresenter7-Proto) | `.pro` protobuf definitions (other track) | MIT | none |

---

## 7. Open questions for the user

1. Is a **Ukrainian** translation needed, and which one (Ohienko, Khomenko, modern UBS)? Any **modern Russian** one (NRT, СРП, BTI)?
2. Should verse text come from **ProPresenter's installed Bibles** (identical to what ProPresenter shows, KJ21 stays inside its licence scope) or from **bundled public-domain data**? Recommendation: both, behind one interface.
3. In two-language mode, which language's numbering do pasted references use? Proposal: the primary or first language.
4. Text clean-up preferences: `[added words]` keep, strip or italicize? Convert `` `quotes' `` to «»? Keep Psalm superscriptions?
5. May the app use the ProPresenter API at runtime for previews and verification, and optionally playlist insertion? It needs the API enabled, which it already is on port 58098, and the API has no authentication.

## 8. Artifacts (scratchpad, not part of the repo)

- `bible_research/files/*.rvbible`: copies. `bible_research/{kjv21,rst}/`: extracted SQLite and metadata.
- `bible_research/scripts/poc_lookup.py`: parse a reference and read the verse from the SQLite copy.
- `bible_research/scripts/vrs_check.py`: KJ21↔RST versification check.
- `bible_research/api/*.json`: raw API responses. `bible_research/web/swagger.json`: OpenAPI spec. `web/endpoints.txt`: endpoint list.
- `bible_research/dl_getbible/{synodal,ukrogienko}.json`: sample offline datasets.
- `bible_research/pp_strings_grep.txt`: ProPresenter UI labels for Bible and import.
