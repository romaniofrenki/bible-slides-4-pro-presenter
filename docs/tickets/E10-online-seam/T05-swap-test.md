---
status: in-progress
depends_on: [E10-T04]
---

# E10-T05: The swap test

A test-only third provider, unlike YouVersion and the library's test provider, passes the same contract, and adding it touches only its own files.

Covers: SRC-12

## Acceptance

- [x] `FixedListProvider` and its fixture, in the test target only, as the [design's swap test](../../designs/online-sources.md#tests) says: keyless, its listing an `OnlineCall.answer`, its own URL scheme and JSON shape.
- [x] `ProviderContract` passes for it, in one line in its own test file.
- [x] The PR's `git diff --stat main...` lists only its own files (plus this ticket and the board), shown in the gate file.
- [x] If the contract can't pass without a change elsewhere, that change is made in a separate PR first, and the reason goes in the Notes and the design.

## Sub-tickets

- [x] The provider, its fixture, the contract line.

## Notes

- `PlainJSONProvider`, first planned for this ticket, became the library's own test provider in E10-T03 and moved to TestSupport in E10-T06; this ticket proves the swap with a third provider instead (decided 2026-12-10).
- The contract assumed a listing is always requested; E10-T10 (#77) relaxed that check in its own PR first, and the design says so.
- `FixedListProvider`: keyless, host `texts.fixedlist.example`, the listing an `OnlineCall.answer`, the index `/canon?version=…` with verse counts, chapters `/texts?q=GEN+1&version=…` answering `{"passages":["[1] words [2] words"]}`.
