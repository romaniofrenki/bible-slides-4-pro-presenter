---
date: 2026-12-10
kind: literature
---

# The YouVersion Platform API

> [!NOTE] Correction 2026-12-13
> **The listing has no copyright notice (confirmed, 2026-12-10, in E10-T04).** `GET /bibles` answers `copyright` and `promotional_content` as null for the key's Bibles, even when asked for them by `fields[]`. Only `GET /bibles/{id}` has them, so the notice is read from there ([system](../system/online-sources.md#youversion-providersyouversionswift)). For NIV and НРП it is plain text.

What the YouVersion Platform API offers for fetching modern translations at run time, what its documentation and the Bibles' licence ask of an app, and what one key's calls showed. The design that follows from it: [online sources](../designs/online-sources.md). No Bible text is quoted here; the recorded responses stay in the gitignored `local/scratch/youversion/`.

## Sources

| Source | Read |
|---|---|
| [API reference](https://developers.youversion.com/api) | endpoints, parameters, response fields |
| [API usage](https://developers.youversion.com/api-usage) | base URL, the key header, passage IDs |
| [Error codes](https://developers.youversion.com/error-codes) | statuses, bodies, rate limiting |
| [Caching](https://developers.youversion.com/guides/caching) | what may be kept, and for how long |
| [Copyright and attribution](https://developers.youversion.com/sdks/javascript/guides/copyright-and-attribution), [Display Bible HTML](https://developers.youversion.com/guides/display-bible-html) | the copyright notice, the HTML format |
| [Licenses endpoint](https://developers.youversion.com/api/licenses) | each Bible's licence |
| [Platform terms](https://platform.youversion.com/terms) | **not read**: the page is drawn by JavaScript and gave no text |
| Calls with the user's key, 2026-12-10 | evidence: shapes, headers, statuses, verse counts (below) |

## Endpoints and shapes (confirmed)

Base `https://api.youversion.com/v1`; every call carries the header `X-YVP-App-Key`.

| Call | Answer |
|---|---|
| `GET /bibles?language_ranges[]=en` (the language is required: 422 without it; `page_size` 1–99, `page_token`) | `{data: [Bible], next_page_token, total_size}`; only the Bibles licensed to the key, unless `all_available=true` |
| `GET /bibles/{id}` | one Bible: `id` (a number), `abbreviation`, `localized_abbreviation`, `title`, `localized_title`, `language_tag`, `copyright` (the notice, several lines), `promotional_content`, `publisher_name`, `publisher_url`, `books` (USFM codes) |
| `GET /bibles/{id}/index` | `{text_direction, books: [{id (USFM), title, full_title, abbreviation, canon, intro, chapters: [{id, passage_id, title, verses: [{id, passage_id, title}]}]}]}`. A chapter's verse count is the length of its `verses`. About 1.6 MB for a whole Bible |
| `GET /bibles/{id}/passages/{passage}` with `format=text` or `html`, `include_headings`, `include_notes` | `{id, content, reference}`; `passage` is `JHN.3.16`, `JHN.3.16-18` or `JHN.3` (a whole chapter). A range across a chapter's end is a 404. Headings and notes come only in HTML, by default only for a whole chapter |

**Only the HTML marks the verses.** `format=text` gives a passage as one run of words with no verse numbers, so a chapter can't be split into verses from it. The HTML is a small, regular vocabulary, the same in both Bibles below and with no character entities:

| Element | Holds |
|---|---|
| `<div class="p">`, `q1`, `q2`, `<div>` | paragraphs and poetry lines |
| `<span class="yv-v" v="16"></span>` | an empty marker: verse 16 starts here |
| `<span class="yv-vlbl">16</span>` | the printed verse number (a missing verse prints `[21]` and has no words) |
| `<div class="d">` | a Psalm's title before verse 1 |
| `<div class="s1 yv-h">` | a section heading (only when asked for) |
| `<span class="yv-n f">` with `fr`, `ft`, `fq`, `fqa`, `ref usfm="…"` inside | a footnote (only when asked for) |
| `wj`, `nd`, `add`, `qs`, `tl` spans | words of Jesus, the divine name, added words, `Selah`, a transliteration: printed words |

## Errors, limits and caching (confirmed)

- **Statuses:** 401 a missing or unknown key (a gateway body, `{"fault": …}`); 403 `{"message":"Forbidden"}` for a Bible not licensed to the key, its metadata included; 404 an unknown Bible, book, chapter or verse, or a range across chapters (often an empty body); 412 the key's app was archived; 422 a request that fails validation; 429 rate limited, with `Retry-After` and a plain-text body; 5xx to be retried and never cached.
- **Rate limits** are per key; no number is published and no header reports what is left (checked on the answers below). Only `Retry-After` on a 429.
- **Caching:** the guide says text is licensed for display, not download: no building one's own copy, no bulk download, no permanent storage. An answer may be reused only while its `Cache-Control` allows; none, `no-cache` or `no-store` means no reuse. Every answer seen, passages and index alike, said `public, max-age=3600` and `Vary: Accept, Accept-Encoding, Accept-Language, X-YVP-App-Key, Origin`.
- **Attribution:** an app always shows a Bible's copyright notice with its text, as the licence says; the notice is the Bible's `copyright` field (else `promotional_content`), fetched fresh rather than kept, shown as plain text.

## Licences (likely)

Each Bible is licensed by its publisher to the organization that registered the key, accepted in the Platform portal; `GET /licenses?bible_id=` names the licence and links its text (for NIV and НРП: a publisher's licence, shown as not yet accepted for this key). The licence asks that its terms stay confidential, so they are not recorded here; what the app does follows the service's public guides above ([design](../designs/online-sources.md#use-within-the-services-terms)).

## The key's Bibles (evidence, confirmed)

Listed for `en` and `ru` with this key: 20 English and 5 Russian Bibles. The three asked for:

| Asked for | ID | Abbreviation | Language | Numbering (from the index's verse counts) |
|---|---|---|---|---|
| NIV | 111 (NIV 2011) | `NIV` | `en` | the `eng` scheme in all 1,189 chapters |
| НРП | 143 (New Russian Translation 2023) | `НРП` | `ru` | the `rsc` scheme in every chapter but two: Romans 14 has 23 verses and 16 has 27, so the doxology is 16:25–27 (the scheme's 14:24–26) |
| NLT | none | | | not on the platform at all |

- Each lists 66 books with every verse of every chapter, numbered from 1 with no gaps. A verse that modern editions leave out keeps its place: NIV's Matthew 17:21 is listed, and its HTML has the number `[21]` and no words.
- Book names come per Bible: `Psalms` / `Psalm` (title / abbreviation) in NIV, `Псалтирь` / `Пс.` in НРП.
- A Psalm's title: NIV prints it before verse 1 (`<div class="d">`, as the `eng` scheme's verse 0); НРП numbers it as verse 1, as the Synodal does.
- A whole chapter, `JHN.3`, answers with every verse's marker; a range (`PSA.3.1-2`) leaves out the title before verse 1.
- An unlicensed Bible (`/bibles/1/passages/JHN.3.16`) answers 403; a verse past the chapter's end (`JHN.3.99`) answers 404.
