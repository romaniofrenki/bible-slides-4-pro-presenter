---
date: 2026-12-07
area: tech
status: accepted
---

# 0006: The Swift types are generated from the 22.1 `.proto` files; the version stamp stays 21.2

## Context

[0005](0005-domain-model-and-one-format-module.md) pins the schema and the version stamp to the ProPresenter installed on the development Mac (21.2). The community `.proto` files in `spikes/proto` are from 22.1, a superset of 21.2. Spike S1 imported a file encoded with the 22.1 schema and stamped as 21.2: ProPresenter 21.2 kept every field, and decoding its saved copy left 0 unknown fields ([import and fit tests](../research/2026-12-07-import-and-fit-tests.md)). Finding the exact 21.2 files would mean another external fetch and safety check, for no difference the writer uses.

## Decision

- **Schema:** the generated Swift types in `ProPresenterSchema` come from the 22.1 `.proto` files already in `spikes/proto`, at their recorded commit.
- **Stamp:** `application_info` stays stamped with the installed version (21.2 now), as 0005 says (PL-3).
- This replaces only 0005's "schema pinned to 21.2". The rest of 0005 holds.

## Rejected

- **Fetching the 21.2 `.proto` files:** they add a fetch and a safety check, and the writer would gain nothing that S1 didn't already prove.
