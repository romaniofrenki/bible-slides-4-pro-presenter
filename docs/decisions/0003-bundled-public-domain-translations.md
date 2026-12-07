---
date: 2026-12-07
area: product
status: accepted
---

# 0003: Verse text comes from bundled public-domain translations, starting with the Russian Synodal

## Context

The Bibles installed in ProPresenter can be read, because older ones are ZIP files holding SQLite. But they are tied to a ProPresenter license and a machine, newer ones use a different format, and some, like KJ21, are under copyright ([bible sources](../research/2026-12-07-bible-sources.md)). The Russian Synodal is in the public domain and is the church's main translation.

## Decision

- **One source interface.** Verse text comes through a single interface, so new sources can be added later.
- **First source:** translations bundled with the app, public domain only. The Russian Synodal comes first and is the test translation, plus one public-domain English translation for testing two languages (SRC-3).
- **Never shipped:** text under copyright is never bundled or committed.
- **Later sources:** reading ProPresenter's installed Bibles (SRC-4) and translations from files the user supplies (SRC-5).

## Rejected

- **Reading ProPresenter's installed Bibles first.** It works only where ProPresenter and its license are present, its formats differ by version, and its licensing is unclear.
- **An online Bible API.** The app has to work offline, and the API keys and terms differ per translation.
