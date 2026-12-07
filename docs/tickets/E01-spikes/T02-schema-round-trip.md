---
status: done
pr: 3
---

# E01-T02: S3, the package skeleton, the generated schema and the round-trip

Create the SwiftPM package with the generated `ProPresenterSchema` target, and prove that Swift types decode and re-encode the user's files byte for byte.

Covers: — (a spike; the base of [0005](../../decisions/0005-domain-model-and-one-format-module.md) and [0006](../../decisions/0006-schema-from-22-1-protos.md))

## Acceptance

- [x] `Package.swift` at the repo root depends on swift-protobuf with `exact: "1.42.1"` and uses no build plugin. `Package.resolved` is committed, and its revision is the commit the safety check recorded.
- [x] `Sources/ProPresenterSchema/` holds only generated `*.pb.swift` files, produced from `spikes/proto` by a committed script that anyone can rerun; the files are committed.
- [x] `swift build` and `swift test` are green. One test builds a presentation in code, encodes and decodes it, and gets an equal value back; another shows that unknown fields survive a round-trip.
- [x] A spike under `spikes/` decodes and re-encodes `Test.pro`, the `Basic theme` theme file and the three reference presentations with the Swift types, reading the originals and writing only under `local/scratch/`. It reports byte-identical or not for each file.
- [x] If any file isn't byte-identical: the `protoc --decode` text of input and output is identical, and the byte differences are explained.
- [x] A dated research note records the result per file.

## Sub-tickets

- [x] The package, the generation script, the generated schema target, and its two tests.
- [x] The round-trip spike, run on the five files.
- [x] The research note.

## Notes

- **Type names:** the `.proto` files set `swift_prefix = "RVData_"`, so the types are `RVData_Presentation`, `RVData_Template.Document` and so on, not `Rv_Data_…`.
- **Generated set:** only the import closure of `presentation.proto` and `template.proto` (34 files). `google/protobuf/*` is skipped; the runtime ships it.
- **Result:** all five files are byte-identical with no unknown fields, so the `protoc --decode` comparison never had to run ([research](../../research/2026-12-07-swift-protobuf-round-trip.md)).
- **Spike packaging:** `spikes/roundtrip` is its own package with a path dependency on the root; it resolves and builds. Its outputs go to the main checkout's `local/scratch/s3/`, also when run from a worktree.
- **Untested:** that an unknown field from a real newer ProPresenter file survives (only an injected one is tested).
