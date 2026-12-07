---
date: 2026-12-07
area: tech
status: accepted
---

# 0001: A native macOS app in Swift, with a SwiftUI window

## Context

The app runs on the church's Mac mini, next to ProPresenter. Its core feature is deciding whether a verse fits in a theme's text box (SPL-2, SPL-6), and that only works if the app wraps text exactly as ProPresenter does. ProPresenter on the Mac uses Apple's text system and writes Cocoa RTF. Measuring a ProPresenter split with Apple's text system (TextKit) reproduced the split point exactly ([format](../research/2026-12-07-pro-file-format.md)). ProPresenter on Windows uses a different text engine, so its line breaks differ anyway.

## Decision

- **Platform:** macOS only, in Swift (SwiftPM).
- **Structure:**
  - a core library without any UI;
  - a command-line tool, used first and for regression runs;
  - a SwiftUI desktop app.
- **One text system for everything.** Measuring, the preview and the RTF output all use AppKit/TextKit, so all three see the same text.
- **No server.** No browser UI, no Electron.

## Rejected

- **Browser UI served by a local server.** Its only advantage is access from other machines; the downsides:
  - the browser lays out text differently from ProPresenter, so the preview can't be exact;
  - a server has to be started and kept running.

  If Windows teammates need the app, the core can serve a web page later.
- **Electron or Tauri with TypeScript.** It is heavy, and it would still need a Swift helper to measure text exactly.
- **Python core with a web UI.** Three languages, awkward packaging on the Mac mini, RTF written by hand, and only an approximate preview.
- **A Windows version.** An exact fit is tied to the machine that renders the slides, and the service runs on the Mac mini.
