---
date: 2026-12-07
kind: evidence
---

# ProPresenter network API

What ProPresenter's local network API offers, checked against the user's running instance with read-only `GET` calls to `127.0.0.1` and against the [OpenAPI spec](https://openapi.propresenter.com/) (raw: `https://openapi.propresenter.com/swagger.json`, 232 operations). Settings were read from a copy of the prefs plist, which holds the remote, ProRemote and stage passwords in plain text.

## The local instance — `confirmed`

- Prefs: `networkEnabled = true`, `networkPort = 58098`; `remoteControlEnabled`, `proRemoteEnabled`, `stageEnabled` are on.
- The app bundle is named `ProPresenter 14.20.03.app` but reports `CFBundleShortVersionString 21.2`. `GET /version` returns `host_description: "ProPresenter 21.2"`, `platform: "mac"`, `api_version: "v1"`. The product is still ProPresenter 7 with year-style version numbers.
- No authentication: every `GET` answered without credentials. Anyone on the LAN can read and trigger.

## What it can and cannot do — `confirmed` (spec)

| Area | Read | Write |
|---|---|---|
| Libraries | `GET /v1/libraries`, `GET /v1/library/{id}`: names, UUIDs, presentations | none |
| Presentations | `GET /v1/presentation/{uuid}`, `/active`, `/focused`: groups (name, RGBA color, uuid), slides (text, label, notes, enabled, size); `GET /v1/presentation/{uuid}/thumbnail/{index}` | none: no create, import, upload, edit or delete |
| Playlists | `GET /v1/playlists`, `GET /v1/playlist/{id}` | `POST /v1/playlists` (create), `PUT /v1/playlist/{id}` (set contents) |
| Themes | `GET /v1/themes`: group › theme › slides (name, uuid, size, background) | `PUT /v1/theme/{id}/slides/{slide}` (details only) |
| Groups | `GET /v1/groups`: global groups and colors | none |
| Bible | nothing | nothing |
| Other | messages, props, looks, macros, timers, stage, clear groups, media/audio playlists, capture, transport | create/update/delete for messages, looks, macros, props, timers, clear groups |

- The API cannot create or import a presentation and has no Bible lookup.
- Theme text boxes are not exposed; their names have to come from the theme files on disk.

## Useful read endpoints — `confirmed` (called on the instance)

- `/version`
- `/v1/libraries` (4 libraries here, including the Bible import library `Другое`), `/v1/library/{uuid}`
- `/v1/playlists`, `/v1/groups`, `/v1/themes`, `/v1/theme/{name}/slides/{uuid}`
- `/v1/presentation/active`, `/v1/presentation/focused`, `/v1/presentation/{uuid}`, `/v1/presentation/{uuid}/thumbnail/{index}`
- `/v1/status/layers`, `/v1/status/slide`, `/v1/looks`, `/v1/macros`

Example: reading the user's `Test` presentation (made with the built-in Bible tool) returned groups named by passage (`Числа 7:12-14`, `Притчи 9:1-6`), per-verse slide labels (`Притчи 9:1` …), hand-set group colors, a verse split mid-verse across two slides, and two-language slides as four text runs (RU verse, RU reference, EN verse, EN reference). Raw RST `` ` `` quotes reach the screen.

## Endpoints with side effects — never call — `confirmed` (spec)

Many of these are `GET` requests that still change the screen or the UI:
- anything ending in `/trigger`, `/focus`, `/clear` or `/{operation}`
- `/v1/find_my_mouse`
- `/v1/timer/{id}/{operation}`
- any `POST`, `PUT` or `DELETE` except the playlist write below

A client has to whitelist pure reads rather than blacklist.

## The playlist write — `confirmed` (spec), not exercised

- `PUT /v1/playlist/{id}` replaces the playlist's whole item list. Items reference existing presentations by UUID; headers carry a color.
- So a presentation can be added to a playlist only after it is already in a library, and the existing items must be re-sent with it.

## Other import paths (not the `.pro` file itself)

`File ▸ Import`, `.proBundle`, `.proPlaylist` and text import are in [the `.pro` file format](2026-12-07-pro-file-format.md). From the app's `Info.plist` document types and `ProPresenter.strings`:

| Path | Themes and named boxes | Groups and colors | Confidence |
|---|---|---|---|
| `.proTheme` import | n/a (imports a theme) | n/a | `confirmed` |
| Legacy `.pro6`/`.pro6x`/`.pro5`/`.pro4` (XML), upgraded on import ("failed to upgrade during import" string exists) | no link to a ProPresenter 7 theme | ProPresenter 6 XML has `RVSlideGrouping` name/color | `likely` |
| `PowerPoint as Presentation…` (native, beta), `…as Images`, `…as Objects and Text` (needs PowerPoint 2016+) | no theme link; objects are copied | no groups | `likely` |
| SongSelect, MultiTracks, Planning Center | song services, not scripture | n/a | `confirmed` |
