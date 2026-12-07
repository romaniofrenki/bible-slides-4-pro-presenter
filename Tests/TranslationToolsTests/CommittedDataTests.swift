import Foundation
import TestSupport
import Testing
import TranslationTools

/// The vetted eBible `russyn` USFM files (gitignored, never committed). E03-T03: this test runs
/// only where that folder exists, and is skipped elsewhere.
private let synodalFolder = LocalFiles.url(env: "EBIBLE_RUSSYN_USFM", default: "local/quarantine/ebible-russyn/usfm")

/// Sources/SlidesCore/Resources/translations/russyn.json in this checkout.
private let committedFile = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Sources/SlidesCore/Resources/translations/russyn.json")

@Suite(.enabled(if: synodalFolder != nil, "E03-T03: the eBible russyn USFM folder is not on this machine"))
struct CommittedDataTests {
    @Test func rebuildGivesTheCommittedBytes() throws {
        let recipe = try TranslationRecipe(decoding: Data(contentsOf: synodalRecipeFile))

        let rebuilt = try TranslationBuilder.build(recipe: recipe, usfmFolder: synodalFolder!).encoded()

        let committed = try Data(contentsOf: committedFile)
        #expect(rebuilt == committed, "rebuild with: swift run build-translation Translations/russyn.recipe.json <usfm-folder> \(committedFile.lastPathComponent)")
    }
}
