import Foundation
import ProPresenterFixtures
import ProPresenterFormat
import SlidesCore
import Testing

/// The format module's errors and the version check say themselves in one plain sentence, where
/// they are defined; reading a theme goes through a copy, and what stops it is said too.
@Suite("Format sentences")
struct FormatSentenceTests {
    @Test func aThemeErrorNamesTheThemeFile() {
        #expect(ProThemeFileError.notATheme("it has no theme slides").sentence(themeFile: "Theme")
            == "the theme file \"Theme\" can't be used: it has no theme slides")
        #expect(ProThemeFileError.notFound.sentence(themeFile: "Theme") == "can't find the theme file \"Theme\"")
        #expect(ProThemeFileError.unreadable.sentence(themeFile: "Theme") == "can't read the theme file \"Theme\"")
        #expect(ProThemeFileError.notAllowed.sentence(themeFile: "Theme") == "not allowed to read the theme file \"Theme\"")
    }

    @Test func aPresentationErrorNamesWhatTheDeckUses() {
        #expect(ProPresentationFileError.unknownBox("B1", layout: "U1").sentence(themeFile: "Theme")
            == "the theme file \"Theme\" has no box B1 in its layout U1, which the deck uses")
        #expect(ProPresentationFileError.invalid([ProPresentationIssue(kind: .slideMatchesNoLayout, group: "G", slide: 2)])
            .sentence(themeFile: "Theme")
            == "the presentation failed the format check:\n  group \"G\", slide 2: the slide is a copy of no layout of the theme")
    }

    @Test func theVersionCheckSaysWhatIsInstalled() {
        let target = ProPresenterVersion.target
        #expect(ProPresenterVersion.Check.matches.sentence == "writes for ProPresenter \(target); installed: the same")
        #expect(ProPresenterVersion.Check.differs(installed: ProPresenterVersion(major: 20, minor: 1, patch: 0, build: "1")).sentence
            == "writes for ProPresenter \(target); warning: the installed ProPresenter is 20.1")
        #expect(ProPresenterVersion.Check.notInstalled.sentence
            == "writes for ProPresenter \(target); no ProPresenter is installed on this Mac")
    }
}

/// `ProThemeFile.readCopy`: the file is only read, by a copy in the given folder.
@Suite("Reading a theme's copy")
struct ThemeCopyTests {
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("ThemeCopyTests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func write(_ data: Data, as path: String) throws -> URL {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    @Test func readsTheThemeFromACopyThatReplacesTheFolder() throws {
        let theme = try write(BasicThemeFixture.data(), as: "Themes/Theme")
        let copies = folder.appendingPathComponent("Cache/theme")
        _ = try write(Data("older".utf8), as: "Cache/theme/Older theme")

        let file = try ProThemeFile.readCopy(of: theme, into: copies)

        #expect(file.theme.layouts.count == 2)
        #expect(try FileManager.default.contentsOfDirectory(atPath: copies.path) == ["Theme"])
        #expect(try Data(contentsOf: copies.appendingPathComponent("Theme")) == BasicThemeFixture.data())
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func aMissingFileIsNotFound() throws {
        #expect(throws: ProThemeFileError.notFound) {
            try ProThemeFile.readCopy(of: folder.appendingPathComponent("Nowhere/Theme"), into: folder.appendingPathComponent("Cache"))
        }
        try? FileManager.default.removeItem(at: folder)
    }

    /// A folder where the file should be: it is there, but it can't be read as a file.
    @Test func aFolderIsUnreadable() throws {
        let theme = folder.appendingPathComponent("Folder/Theme", isDirectory: true)
        try FileManager.default.createDirectory(at: theme, withIntermediateDirectories: true)
        #expect(throws: ProThemeFileError.unreadable) {
            try ProThemeFile.readCopy(of: theme, into: folder.appendingPathComponent("Cache"))
        }
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func aFileThatIsNotAThemeSaysWhy() throws {
        let notes = try write(Data("not a theme".utf8), as: "Notes.txt")
        #expect(throws: ProThemeFileError.notATheme("The file can't be read as a ProPresenter theme.")) {
            try ProThemeFile.readCopy(of: notes, into: folder.appendingPathComponent("Cache"))
        }
        try? FileManager.default.removeItem(at: folder)
    }

    /// As when macOS refuses the folder: the file can't be opened for reading.
    @Test func aFileThatMayNotBeReadIsNotAllowed() throws {
        let theme = try write(BasicThemeFixture.data(), as: "Locked/Theme")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: theme.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: theme.path)
            try? FileManager.default.removeItem(at: folder)
        }
        #expect(throws: ProThemeFileError.notAllowed) {
            try ProThemeFile.readCopy(of: theme, into: folder.appendingPathComponent("Cache"))
        }
    }
}

/// Every typed error the core and the format module can end a run with, in its own sentence
/// (`Explanation`), as the command-line tool prints it and the app shows it (capitalized); also the
/// ones one bundled translation can't reach today.
@Suite("Explanations")
struct ExplanationTests {
    @Test func everyTypedErrorInPlainWords() {
        let reference2 = Slot(role: .reference, language: .second)
        let cases: [(any Error, String)] = [
            (SlotPresetError.layoutNotFound(name: "L"), "the theme file \"Theme\" can't be used: it has no layout named \"L\""),
            (SlotPresetError.ambiguousLayout(name: "L"), "the theme file \"Theme\" can't be used: it has more than one layout named \"L\""),
            (SlotPresetError.boxNotFound(slot: reference2, name: "B", layout: "L"),
             "the theme file \"Theme\" can't be used: its layout \"L\" has no box named \"B\""),
            (SlotPresetError.ambiguousBox(slot: reference2, name: "B", layout: "L"),
             "the theme file \"Theme\" can't be used: its layout \"L\" has more than one box named \"B\""),
            (StylerError.fontNotFound("F"), "the font \"F\" of the theme file \"Theme\" is not installed on this Mac"),
            (SlidePlannerError.noBox(reference2), "the theme file \"Theme\" can't be used: it has no box for the reference in language 2"),
            (SlidePlannerError.tooManyTranslations(3), "a slide holds at most two languages, not 3"),
            (Job.BuildError.noTranslation, "no translation to read the list in"),
            (ProThemeFileError.notATheme("it has no theme slides"), "the theme file \"Theme\" can't be used: it has no theme slides"),
            (ProPresentationFileError.unknownLayout("U1"), "the theme file \"Theme\" has no layout U1, which the deck uses"),
            (ProPresentationFileError.unknownBox("B1", layout: "U1"), "the theme file \"Theme\" has no box B1 in its layout U1, which the deck uses"),
            (ProPresentationFileError.fontNotFound("F"), "the font \"F\" of the theme file \"Theme\" is not installed on this Mac"),
            (ProPresentationFileError.invalid([ProPresentationIssue(kind: .slideMatchesNoLayout, group: "G", slide: 2)]),
             "the presentation failed the format check:\n  group \"G\", slide 2: the slide is a copy of no layout of the theme"),
            (BundledTranslations.LoadError.unknownID("nkjv"), "no bundled translation \"nkjv\"; the bundled ones: russyn, kjv"),
            (BundledTranslations.LoadError.missingFile("russyn"), "the bundled translation \"russyn\" is missing from the tool's resources"),
            (BundledTranslations.LoadError.noResourceBundle(name: "X.bundle", lookedIn: ["/a", "/b"]),
             "the tool's resources are missing: no X.bundle in /a or /b"),
            (CocoaError(.fileReadCorruptFile), "something unexpected went wrong: " + CocoaError(.fileReadCorruptFile).localizedDescription),
        ]
        for (error, words) in cases {
            #expect(Explanation.sentence(of: error, themeFile: "Theme") == words)
        }
    }
}
