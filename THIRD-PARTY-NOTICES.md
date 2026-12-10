# Third-party notices

This project's own code and docs are under the MIT license in [LICENSE](LICENSE). The parts below come from others and keep their own terms.

## ProPresenter `.proto` files

- **What:** the community-made `.proto` descriptions of ProPresenter's file format, version 22.1.
- **Where:** `spikes/proto/`, the copy in `docs/archive/2026-12-07-first-draft/research/prototype/proto_autogen/`, and the Swift code generated from them in `Sources/ProPresenterSchema/`.
- **License:** MIT, copyright (c) 2023 greyshirtguy. The full text is in [spikes/proto/LICENSE](spikes/proto/LICENSE).

## Bible text

- **What:** the bundled Russian Synodal Translation and King James Version, in `Sources/SlidesCore/Resources/translations/`.
- **Source:** eBible.org (`russyn_usfm.zip` and `eng-kjv2006_usfm.zip`). The recipes in `Translations/` give the URLs and checksums.
- **License:** public domain.

No Bible text under copyright is in this repository.

## SwiftProtobuf

- **What:** Apple's Swift Protocol Buffers runtime, fetched by Swift Package Manager (`Package.swift`) and linked into the app. It is not stored in this repository.
- **License:** Apache License 2.0 with Runtime Library Exception: <https://github.com/apple/swift-protobuf/blob/main/LICENSE.txt>.

ProPresenter is a trademark of Renewed Vision. This project is not affiliated with or endorsed by Renewed Vision.
