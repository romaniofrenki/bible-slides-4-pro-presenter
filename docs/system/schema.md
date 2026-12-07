# ProPresenter schema

`ProPresenterSchema` is the SwiftPM target that holds the Swift types for ProPresenter's protobuf format. It is generated code only; nothing in it is written by hand.

## What it holds

- The Swift types for `rv.data.Presentation` (a `.pro` file) and `rv.data.Template.Document` (a theme's `Theme` file), and every message they import: 34 `*.pb.swift` files in `Sources/ProPresenterSchema/`.
- The `.proto` files set `swift_prefix = "RVData_"`, so the types are named `RVData_Presentation`, `RVData_Template.Document`, `RVData_Cue`, `RVData_Slide.Element` and so on.
- The types are `public`. Unknown fields (for example, fields from a newer ProPresenter) keep their values through a decode and re-encode, at any depth. Their position may change: `swift-protobuf` writes a message's unknown fields after all its known fields, so an unknown field numbered below a known one moves, and the bytes differ.
- The schema is the 22.1 one ([0006](../decisions/0006-schema-from-22-1-protos.md)); the version is in `spikes/proto/version.txt`.

## Who may import it

Only `ProPresenterFormat` ([0005](../decisions/0005-domain-model-and-one-format-module.md)), plus the test-only `ProPresenterFixtures` and the tests. `ProPresenterFormat` uses the generated types directly, without a wrapper ([format](format.md)). `SlidesCore` and the executables never depend on this target or on `SwiftProtobuf`.

## Regenerating

```sh
Scripts/generate-schema.sh
```

- Needs Homebrew `protoc` and `protoc-gen-swift` 1.42.1. The script stops if the plugin's version differs from the runtime pin.
- It takes the import closure of `presentation.proto` and `template.proto` in `spikes/proto/`, skipping `google/protobuf/*` (the runtime ships those). The analytics and API files are not generated.
- It deletes the old output first and generates with `Visibility=Public`. The output is deterministic; commit it.
- There is no SwiftPM build plugin: a build never runs `protoc`.

## Pin

- `swift-protobuf` is pinned with `exact: "1.42.1"`. `Package.resolved` is committed and must show revision `e4042831ebb4b6774a88d8c7fa75df6e1b25cd1b`, the commit that was safety-checked.
- Updating the pin means a new safety check, a matching `protoc-gen-swift`, and regenerating.

## Tests

`Tests/ProPresenterSchemaTests/RoundTripTests.swift` builds a presentation and a theme document in code and checks that each decodes to an equal value and re-encodes to the same bytes. Three more tests cover unknown fields: one at the top level, one nested in a slide, and one numbered below known fields, which keeps its value but moves to the end. The round-trip on the user's real files is a spike, not a test ([research](../research/2026-12-07-swift-protobuf-round-trip.md)).

## Credits

- [SwiftProtobuf](https://github.com/apple/swift-protobuf): Apache-2.0 with the Runtime Library Exception.
- The `.proto` files: [greyshirtguy/ProPresenter7-Proto](https://github.com/greyshirtguy/ProPresenter7-Proto), MIT (`spikes/proto/LICENSE`).
