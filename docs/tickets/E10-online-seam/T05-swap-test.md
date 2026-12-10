---
status: todo
depends_on: [E10-T04]
---

# E10-T05: The swap test

A test-only second provider with another URL scheme, JSON shape and key header passes the same contract as YouVersion, and adding it touches only its own files.

Covers: SRC-12

## Acceptance

- [ ] `PlainJSONProvider` and its fixture, in the test target only, as the [design's swap test](../../designs/online-sources.md#tests) says: its paths, `Authorization: Bearer`, its JSON, an index with chapter counts only.
- [ ] `ProviderContract` passes for it, in one line in its own test file.
- [ ] The PR's `git diff --stat main...` lists only its own files (plus this ticket and the board), shown in the gate file.
- [ ] If the contract can't pass without a change elsewhere, that change is made in a separate PR first, and the reason goes in the Notes and the design.

## Sub-tickets

- [ ] The provider, its fixture, the contract line.

## Notes
