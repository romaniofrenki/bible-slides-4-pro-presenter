import ProPresenterFixtures
import ProPresenterFormat
import ProPresenterSchema
import SlidesCore
import Testing

/// Loaded once for the whole suite: the file is a few megabytes.
private let synodal = Result { try BundledTranslations.load("russyn") }

/// From a pasted list's text to `.pro` bytes: the job over the bundled Synodal, the fixture theme
/// and real fonts, then the writer and its validator. Asserts names, counts and labels only,
/// never verse text.
@Suite("List to file")
struct ListToFileTests {
    @Test func aListBecomesAValidatedPresentation() throws {
        let source = try synodal.get()
        let themeFile = try ProThemeFile(data: BasicThemeFixture.data())
        let job = Job(name: "Sunday", list: "Ин 3:16-17\nПритчи 9:1-6; Пс 22:1-6\nНечто 1:1\nИн 3:16-17")
        #expect(job.entries.count == 5)

        let output = try job.build(with: Job.Resources(sources: [source], theme: themeFile.theme,
                                                       measurer: TextKitMeasurer()))
        #expect(output.results[job.entries[3].id] == .notRead(.bookNotFound(name: "Нечто")))
        let deck = output.deck
        #expect(deck.groups.map(\.name) == ["Иоанна 3:16-17", "Притчи 9:1-6", "Псалом 22:1-6", "Иоанна 3:16-17"])
        #expect(deck.groups.map(\.entryID) == [0, 1, 2, 4].map { job.entries[$0].id })
        #expect(deck.groups.allSatisfy { $0.layoutID == BasicThemeFixture.regularLayoutID })
        #expect(deck.groups[0].color != deck.groups[3].color)

        // What holds on any Mac's fonts: every unit once and in order, nothing overflowing, and
        // each group's labels in its own book and chapter.
        let chapters = ["Иоанна 3:", "Притчи 9:", "Псалом 22:", "Иоанна 3:"]
        for (index, group) in deck.groups.enumerated() {
            guard case .planned(let passage) = output.results[try #require(group.entryID)] else {
                Issue.record("group \(index) has no planned entry")
                continue
            }
            #expect(!group.slides.isEmpty)
            #expect(group.slides.flatMap(\.unitIDs) == passage.units.map(\.id), "group \(index) loses, repeats or reorders units")
            #expect(group.slides.allSatisfy { !$0.issues.contains { $0.kind == .overflow } }, "group \(index) overflows")
            #expect(group.slides.first?.label.hasPrefix(chapters[index]) == true)
        }

        let data = try ProPresentationFile.data(for: deck, themeFile: themeFile)
        #expect(ProPresentationFile.issues(in: data, themeFile: themeFile).isEmpty)
        let presentation = try RVData_Presentation(serializedBytes: data)
        #expect(presentation.name == "Sunday")
        #expect(presentation.cueGroups.map(\.group.name) == deck.groups.map(\.name))
        #expect(presentation.cueGroups.map(\.cueIdentifiers.count) == deck.groups.map(\.slides.count))
        #expect(presentation.cues.map { $0.actions.first?.label.text ?? "" } == deck.groups.flatMap { $0.slides.map(\.label) })
        #expect(presentation.cueGroups[0].group.color != presentation.cueGroups[3].group.color)
    }
}
