import Foundation
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `--translation`, `--translation2` and `--typed-in` take a bundled ID or a path to an installed
/// ProPresenter Bible (`.rvbible`), read through a copy in a temporary folder. The Bibles here are
/// made up.
@Suite("make, a translation by its path")
struct TranslationPathTests {
    /// Made-up words in John's place (book 43), in the RST's shape so its set cleans them.
    private func madeUpBible(in sandbox: Sandbox, as name: String = "made-up-ru.rvbible") throws -> URL {
        var fixture = RVBibleFixture(books: [
            RVBibleFixture.Book(43, "От Выдуманного", [RVBibleFixture.Chapter(1, texts: ["Слово кто--то сказал--`тихо'.", "Второе слово."])]),
        ])
        fixture.metadata = ("Made-up Bible", "RST")
        return try fixture.write(to: sandbox.root.appendingPathComponent(name))
    }

    @Test func anArgumentWithASlashOrAFileExtensionIsAPath() {
        #expect(!MakeCommand.isPath("russyn"))
        #expect(!MakeCommand.isPath("kjv"))
        #expect(!MakeCommand.isPath("propresenter:rst-ru"))
        #expect(MakeCommand.isPath("rst-ru.rvbible"))
        #expect(MakeCommand.isPath("RST-RU.RVBIBLE"))
        #expect(MakeCommand.isPath("mine.json"))
        #expect(MakeCommand.isPath("./russyn"))
        #expect(MakeCommand.isPath("/Bibles/rst-ru"))
    }

    @Test func anInstalledBibleByItsPathIsReadThroughACopy() throws {
        let sandbox = try Sandbox(list: "Ин 1:1-2")
        defer { sandbox.remove() }
        let bible = try madeUpBible(in: sandbox)
        let bytes = try Data(contentsOf: bible)

        let result = sandbox.make(["--print-deck", "--mode", "verse", "--translation", bible.path])

        #expect(result.exitCode == 0)
        #expect(result.stderr.contains("1. Ин 1:1-2 → От Выдуманного 1:1-2, 2 slides"))
        #expect(result.stdout.contains("⁽¹⁾Слово кто-то сказал — “тихо”."))
        #expect(try Data(contentsOf: bible) == bytes)
        // The copy was read in a temporary folder of the command's, which is gone.
        #expect(!sandbox.temporaryFolders.isEmpty)
        #expect(sandbox.temporaryFolders.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
    }

    /// A relative path starts at the current folder; `--typed-in` names the same path as the translation it means.
    @Test func aRelativePathAsTheSecondLanguageAndTheTypedInOne() throws {
        let sandbox = try Sandbox(list: "Ин 1:2")
        defer { sandbox.remove() }
        _ = try madeUpBible(in: sandbox)

        let result = sandbox.make(["--print-deck", "--translation", "russyn", "--translation2", "../made-up-ru.rvbible",
                                   "--typed-in", "../made-up-ru.rvbible"])

        #expect(result.exitCode == 0)
        #expect(result.stderr.contains("1. Ин 1:2 → Иоанна 1:2"))
        #expect(result.stdout.contains("⁽²⁾Второе слово."))
    }

    @Test func aFileThatCantBeReadEndsTheRunWithItsSentence() throws {
        let sandbox = try Sandbox(list: "Ин 1:1")
        defer { sandbox.remove() }
        let broken = sandbox.root.appendingPathComponent("broken.rvbible")
        try Data("not a Bible".utf8).write(to: broken)

        #expect(sandbox.make(["--print-deck", "--translation", broken.path])
            == CommandResult(exitCode: 2, stdout: "", stderr: "error: \"broken.rvbible\" isn't a ProPresenter Bible file\n"))
        #expect(sandbox.make(["--print-deck", "--translation2", broken.path])
            == CommandResult(exitCode: 2, stdout: "", stderr: "error: --translation2: \"broken.rvbible\" isn't a ProPresenter Bible file\n"))
        #expect(sandbox.temporaryFolders.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
    }

    @Test func aMissingFileIsAnErrorWithItsName() throws {
        let sandbox = try Sandbox(list: "Ин 1:1")
        defer { sandbox.remove() }

        let result = sandbox.make(["--print-deck", "--typed-in", "gone.rvbible"])

        #expect(result.exitCode == 2)
        #expect(result.stderr.hasPrefix("error: --typed-in: can't copy \"gone.rvbible\": "))
    }

    /// The app's own translation file comes with importing (SRC-5); until then a path is a `.rvbible`.
    @Test func aPathToAnotherFileIsRefused() throws {
        let sandbox = try Sandbox(list: "Ин 1:1")
        defer { sandbox.remove() }

        #expect(sandbox.make(["--print-deck", "--translation", "mine.json"]) == CommandResult(
            exitCode: 2, stdout: "",
            stderr: "error: \"mine.json\" can't be read: a translation given by its path must be a ProPresenter Bible (.rvbible)\n"
        ))
    }
}
