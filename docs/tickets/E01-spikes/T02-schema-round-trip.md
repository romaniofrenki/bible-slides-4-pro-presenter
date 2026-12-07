---
status: todo
---

# E01-T02: S3, the package skeleton, the generated schema and the round-trip

Create the SwiftPM package with the generated `ProPresenterSchema` target, and prove that Swift types decode and re-encode the user's files byte for byte.

Covers: — (a spike; the base of [0005](../../decisions/0005-domain-model-and-one-format-module.md) and [0006](../../decisions/0006-schema-from-22-1-protos.md))

## Acceptance

- [ ] `Package.swift` at the repo root depends on swift-protobuf with `exact: "1.42.1"` and uses no build plugin. `Package.resolved` is committed, and its revision is the commit the safety check recorded.
- [ ] `Sources/ProPresenterSchema/` holds only generated `*.pb.swift` files, produced from `spikes/proto` by a committed script that anyone can rerun; the files are committed.
- [ ] `swift build` and `swift test` are green. One test builds a presentation in code, encodes and decodes it, and gets an equal value back; another shows that unknown fields survive a round-trip.
- [ ] A spike under `spikes/` decodes and re-encodes `Test.pro`, the `Basic theme` theme file and the three reference presentations with the Swift types, reading the originals and writing only under `local/scratch/`. It reports byte-identical or not for each file.
- [ ] If any file isn't byte-identical: the `protoc --decode` text of input and output is identical, and the byte differences are explained.
- [ ] A dated research note records the result per file.

## Sub-tickets

- [ ] The package, the generation script, the generated schema target, and its two tests.
- [ ] The round-trip spike, run on the five files.
- [ ] The research note.

## Notes
