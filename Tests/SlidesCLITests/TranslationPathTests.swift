import Foundation
@testable import SlidesCLI
import SlidesCore
import Testing
import TestSupport

/// `--translation`, `--translation2` and `--typed-in` take a bundled ID, a path to an installed
/// ProPresenter Bible (`.rvbible`), read through a copy in a temporary folder, or a path to the
/// app's own translation file. The Bibles and files here are made up.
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

    @Test func anInstalledBibleByItsPathIsReadThroughACopy() async throws {
        let sandbox = try Sandbox(list: "Ин 1:1-2")
        defer { sandbox.remove() }
        let bible = try madeUpBible(in: sandbox)
        let bytes = try Data(contentsOf: bible)

        let result = await sandbox.make(["--print-deck", "--mode", "verse", "--translation", bible.path])

        #expect(result.exitCode == 0)
        #expect(result.stderr.contains("1. Ин 1:1-2 → От Выдуманного 1:1-2, 2 slides"))
        #expect(result.stdout.contains("⁽¹⁾Слово кто-то сказал — “тихо”."))
        #expect(try Data(contentsOf: bible) == bytes)
        // The copy was read in a temporary folder of the command's, which is gone.
        #expect(!sandbox.temporaryFolders.isEmpty)
        #expect(sandbox.temporaryFolders.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
    }

    /// A relative path starts at the current folder; `--typed-in` names the same path as the translation it means.
    @Test func aRelativePathAsTheSecondLanguageAndTheTypedInOne() async throws {
        let sandbox = try Sandbox(list: "Ин 1:2")
        defer { sandbox.remove() }
        _ = try madeUpBible(in: sandbox)

        let result = await sandbox.make(["--print-deck", "--translation", "russyn", "--translation2", "../made-up-ru.rvbible",
                                   "--typed-in", "../made-up-ru.rvbible"])

        #expect(result.exitCode == 0)
        #expect(result.stderr.contains("1. Ин 1:2 → Иоанна 1:2"))
        #expect(result.stdout.contains("⁽²⁾Второе слово."))
    }

    @Test func aFileThatCantBeReadEndsTheRunWithItsSentence() async throws {
        let sandbox = try Sandbox(list: "Ин 1:1")
        defer { sandbox.remove() }
        let broken = sandbox.root.appendingPathComponent("broken.rvbible")
        try Data("not a Bible".utf8).write(to: broken)

        #expect(await sandbox.make(["--print-deck", "--translation", broken.path])
            == CommandResult(exitCode: 2, stdout: "", stderr: "error: \"broken.rvbible\" isn't a ProPresenter Bible file\n"))
        #expect(await sandbox.make(["--print-deck", "--translation2", broken.path])
            == CommandResult(exitCode: 2, stdout: "", stderr: "error: --translation2: \"broken.rvbible\" isn't a ProPresenter Bible file\n"))
        #expect(sandbox.temporaryFolders.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
    }

    @Test func aMissingFileIsAnErrorWithItsName() async throws {
        let sandbox = try Sandbox(list: "Ин 1:1")
        defer { sandbox.remove() }

        let result = await sandbox.make(["--print-deck", "--typed-in", "gone.rvbible"])

        #expect(result.exitCode == 2)
        #expect(result.stderr.hasPrefix("error: --typed-in: can't copy \"gone.rvbible\": "))
    }

    /// Any other path is the app's own translation file (SRC-5), read with the import's checks.
    @Test func aTranslationFileByItsPathIsRead() async throws {
        let sandbox = try Sandbox(list: "Ин 1:1-2")
        defer { sandbox.remove() }
        let data = TranslationData(
            info: TranslationInfo(id: "made-up", name: "Выдуманный", shortName: "ВЫД", language: "ru",
                                  numbering: Numbering(scheme: "rsc", corrections: [])),
            books: [TranslationData.BookData(code: "JHN", name: "От Выдуманного", chapters: [[nil, "Первое слово.", "Второе слово."]])]
        )
        let file = sandbox.root.appendingPathComponent("mine.json")
        try data.encoded().write(to: file)

        let result = await sandbox.make(["--print-deck", "--mode", "verse", "--translation", file.path])

        #expect(result.exitCode == 0)
        #expect(result.stderr.contains("1. Ин 1:1-2 → От Выдуманного 1:1-2, 2 slides"))
        #expect(result.stdout.contains("⁽¹⁾Первое слово."))
    }

    @Test func aTranslationFileThatCantBeReadEndsTheRunWithItsSentence() async throws {
        let sandbox = try Sandbox(list: "Ин 1:1")
        defer { sandbox.remove() }
        let other = sandbox.root.appendingPathComponent("other.json")
        try Data(#"{"books": []}"#.utf8).write(to: other)
        let empty = sandbox.root.appendingPathComponent("empty.json")
        try TranslationData(info: TranslationInfo(id: "empty", name: "Пустой", shortName: "П", language: "ru",
                                                  numbering: Numbering(scheme: "rsc", corrections: [])),
                            books: []).encoded().write(to: empty)

        #expect(await sandbox.make(["--print-deck", "--translation", other.path]) == CommandResult(
            exitCode: 2, stdout: "", stderr: "error: \"other.json\" isn't a translation file: no \"info\"\n"
        ))
        #expect(await sandbox.make(["--print-deck", "--translation2", empty.path]) == CommandResult(
            exitCode: 2, stdout: "", stderr: "error: --translation2: \"empty.json\" holds no verses\n"
        ))
        let gone = await sandbox.make(["--print-deck", "--typed-in", "gone.json"])
        #expect(gone.exitCode == 2)
        #expect(gone.stderr.hasPrefix("error: --typed-in: can't read \"gone.json\": "))
    }
}
