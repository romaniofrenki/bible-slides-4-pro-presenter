import BibleSlidesUI
import Foundation
import SlidesCore
import Testing

/// The theme is read from a copy in the cache folder; what can't be read is said in words, and
/// another file recovers without a restart (review focus 3).
@MainActor
struct ThemeTests {
    let harness: Harness

    init() throws {
        harness = try Harness()
    }

    /// Each read copies the file into a folder of its own under `<cache>/theme/`, reads the copy
    /// and removes the folder: nothing is left, and the original's folder is unchanged.
    @Test func theThemeIsReadFromACopyInTheCacheFolder() async throws {
        let before = try listing(of: harness.themeFile.deletingLastPathComponent())
        let model = await harness.model()
        await model.read("Ин 3:16")
        #expect(model.theme != nil)
        let copies = harness.themeCopies
        #expect(copies.count == 1)
        #expect(copies.first?.folder.deletingLastPathComponent().standardizedFileURL
            == harness.cacheFolder.appendingPathComponent("theme").standardizedFileURL)
        #expect(try copies.first?.data == Data(contentsOf: harness.themeFile))
        #expect(try leftCopies() == [])
        #expect(try listing(of: harness.themeFile.deletingLastPathComponent()) == before)
    }

    @Test func aMissingThemeFileIsNamedAndTheListStaysEditable() async {
        let missing = harness.folder.appendingPathComponent("Nowhere/Theme")
        let model = await harness.model(themeFile: missing)
        #expect(model.theme == nil)
        #expect(model.themeProblem?.file == missing)
        #expect(model.themeProblem?.sentence.contains("\"Theme\"") == true)
        #expect(model.problem == model.themeProblem?.sentence)
        #expect(model.output == nil)

        await model.read("Ин 3:16")
        model.add("Ин 4:1", after: nil)
        await model.settled()
        #expect(model.entries.count == 2)
        #expect(model.output == nil)
        #expect(model.problem == model.themeProblem?.sentence)
    }

    @Test func aFileThatIsNotAThemeIsNamed() async throws {
        let notATheme = try harness.write(Data("not a theme".utf8), as: "Notes/Notes.txt")
        let model = await harness.model(themeFile: notATheme)
        #expect(model.themeProblem?.file == notATheme)
        #expect(model.themeProblem?.sentence.contains("\"Notes.txt\"") == true)
        #expect(model.output == nil)
    }

    @Test func aThemeWithoutTheBibleLayoutsIsTheProblem() async throws {
        let file = try harness.writeTheme(as: "Other/Theme") { document in
            for index in document.slides.indices { document.slides[index].name = "Something else \(index)" }
        }
        let model = await harness.model(themeFile: file)
        #expect(model.themeProblem == nil)
        #expect(model.problem?.contains("BibleVerses Regular") == true)
        #expect(model.output == nil)
    }

    @Test func aFontThatIsNotInstalledIsTheProblem() async throws {
        let font = "MadeUpFontThatIsNotInstalled"
        let file = try harness.writeTheme(as: "Other/Theme") { document in
            for slide in document.slides.indices {
                for element in document.slides[slide].baseSlide.elements.indices {
                    document.slides[slide].baseSlide.elements[element].element.text.attributes.font.name = font
                }
            }
        }
        let model = await harness.model(measurer: TextKitMeasurer(), themeFile: file)
        await model.read("Ин 3:16")
        #expect(model.problem?.contains(font) == true)
        #expect(model.output == nil)
        #expect(model.entries.count == 1)

        model.chooseThemeFile(harness.themeFile)
        await model.settled()
        #expect(model.problem == nil)
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])
    }

    @Test func choosingAnotherFileRecoversWithoutARestart() async throws {
        let missing = harness.folder.appendingPathComponent("Nowhere/Theme")
        let model = await harness.model(themeFile: missing)
        await model.read("Ин 3:16")
        model.chooseThemeFile(harness.themeFile)
        await model.settled()
        #expect(model.themeProblem == nil)
        #expect(model.problem == nil)
        #expect(model.theme != nil)
        #expect(model.groups.map(\.name) == ["Иоанна 3:16"])
    }

    @Test func choosingAFileThatCantBeReadNamesIt() async throws {
        let model = await harness.model()
        let notATheme = try harness.write(Data("not a theme".utf8), as: "Notes/Notes.txt")
        model.chooseThemeFile(notATheme)
        await model.settled()
        #expect(model.themeProblem?.file == notATheme)
        #expect(model.output == nil)
    }

    @Test func aChosenThemeIsReadThroughItsOwnCopyAndIsRemembered() async throws {
        let other = try harness.writeTheme(as: "Other/Other theme") { _ in }
        let model = await harness.model()
        model.chooseThemeFile(other)
        await model.settled()
        #expect(harness.themeCopies.map { $0.data != nil } == [true, true])
        #expect(Set(harness.themeCopies.map(\.folder)).count == 2, "each read has its own folder")
        #expect(try leftCopies() == [])

        let next = await harness.model()
        #expect(next.themeFile == other)
        #expect(next.theme != nil)
    }

    @Test func choosingAThemeIsNotAnUndoStep() async throws {
        let model = await harness.model()
        await model.read("Ин 3:16")
        model.chooseThemeFile(harness.themeFile)
        #expect(!model.canUndo)
    }

    /// What is left under `<cache>/theme/`.
    private func leftCopies() throws -> [String] {
        let folder = harness.cacheFolder.appendingPathComponent("theme")
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: folder.path)
    }

    /// Each file's name and modification date in a folder.
    private func listing(of folder: URL) throws -> [String: Date] {
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        var result: [String: Date] = [:]
        for name in names {
            let attributes = try FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(name).path)
            result[name] = attributes[.modificationDate] as? Date
        }
        return result
    }
}
