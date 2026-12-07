// swift-tools-version: 6.0
// Spike S3: decode and re-encode real ProPresenter files with the generated Swift types.
import PackageDescription

let package = Package(
    name: "roundtrip",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(name: "BibleVersesForProPresenter", path: "../.."),
    ],
    targets: [
        .executableTarget(
            name: "roundtrip",
            dependencies: [.product(name: "ProPresenterSchema", package: "BibleVersesForProPresenter")]
        ),
    ]
)
