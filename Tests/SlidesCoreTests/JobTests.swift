import CoreGraphics
import Foundation
import SlidesCore
import TestSupport
import Testing

// Made-up texts only: verse v of chapter c is `И c:v` (or `J c:v`), never Bible text.

private let rsc = Numbering(scheme: "rsc", corrections: [])

/// A made-up chapter of `last` verses, `"<tag> c:v"` each, no title.
private func chapter(_ tag: String, _ number: Int, last: Int) -> [String?] {
    [nil] + (1...last).map { "\(tag) \(number):\($0)" }
}

/// A made-up translation: John 1–4 (20 verses each) and Proverbs 1–9 (18 verses each).
private func translation(_ id: String, john: String, proverbs: String, tag: String,
                         numbering: Numbering = rsc) -> TranslationData {
    TranslationData(
        info: TranslationInfo(id: id, name: id, shortName: id, language: "ru", numbering: numbering),
        books: [
            .init(code: "PRO", name: proverbs, chapters: (1...9).map { chapter(tag + "п", $0, last: 18) }),
            .init(code: "JHN", name: john, chapters: (1...4).map { chapter(tag, $0, last: 20) }),
        ])
}

private let one = translation("one", john: "Иоанна", proverbs: "Притчи", tag: "И")
private let two = translation("two", john: "John", proverbs: "Proverbs", tag: "J")

private let john = Book(code: "JHN")!

private func id(_ chapter: Int, _ verse: Int) -> VerseUnitID {
    VerseUnitID(translationID: "one", book: john.number, chapter: chapter, verse: verse)
}

private func box(_ name: String, font: String) -> Box {
    Box(id: "id-" + name, name: name, frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        style: BoxStyle(fontName: font, fontSize: 10))
}

/// The Basic theme's two layouts, with its box names: `regular` and `double`.
private func theme(font: String = "Fake", layouts: Set<String> = ["regular", "double"],
                   regularBoxes: [String] = ["bibleVerse", "Reference"]) -> Theme {
    let all = [
        Layout(id: "regular", name: "BibleVerses Regular", size: CGSize(width: 1920, height: 1080),
               boxes: regularBoxes.map { box($0, font: font) }),
        Layout(id: "double", name: "BibleVerses Double Lang", size: CGSize(width: 1920, height: 1080),
               boxes: ["bibleVerse_main", "reference_main", "bibleVerse_de", "reference_de"].map { box($0, font: font) }),
    ]
    return Theme(layouts: all.filter { layouts.contains($0.id) })
}

/// Verse boxes of 2 lines of 10 characters: `И 3:16` with its number is 8, so two verses share a
/// slide (8 + 1 + 8) and three don't. Reference boxes hold anything.
private let measurer = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: [
    "Reference": (100, 1), "reference_main": (100, 1), "reference_de": (100, 1),
])

private let red = RGBAColor(red: 1, green: 0, blue: 0, alpha: 1)
private let green = RGBAColor(red: 0, green: 1, blue: 0, alpha: 1)
private let blue = RGBAColor(red: 0, green: 0, blue: 1, alpha: 1)
private let white = RGBAColor(red: 1, green: 1, blue: 1, alpha: 1)

private func resources(_ sources: [any VerseSource] = [one], theme: Theme = theme(),
                       measurer: any Measurer = measurer, palette: Palette = Palette(colors: [red, green, blue])) -> Job.Resources {
    Job.Resources(sources: sources, theme: theme, measurer: measurer, palette: palette)
}

private func job(_ texts: String...) -> Job {
    Job(name: "Service", entries: texts.map { ListEntry(text: $0) })
}

/// The verse numbers on each slide of a group.
private func runs(_ group: DeckGroup) -> [[Int]] {
    group.slides.map { $0.unitIDs.map(\.verse) }
}

struct JobTests {
    // MARK: - The list

    @Test func listBecomesEntriesWithStandaloneText() {
        let job = Job(name: "Service", list: "Ин 3:16; 4:1\nПритчи 9:1-2")
        #expect(job.name == "Service")
        #expect(job.entries.map(\.text) == ["Ин 3:16", "Ин 4:1", "Притчи 9:1-2"])
        #expect(job.entries.allSatisfy { $0.mode == nil && $0.overrides.isEmpty && $0.color == nil })
    }

    @Test func eachEntryHasItsOwnID() {
        let job = Job(name: "Service", list: "Ин 3:16; Ин 3:16\nИн 3:16")
        #expect(job.entries.count == 3)
        #expect(Set(job.entries.map(\.id)).count == 3)
    }

    @Test func listSettingsHaveTheirDefaults() {
        let job = job("Ин 3:16")
        #expect(job.mode == .joinIfFits)
        #expect(job.referenceMode == .slide)
        #expect(job.showVerseNumbers)
        #expect(job.referenceFollowsText)
        #expect(!job.showTranslationName)
    }

    // MARK: - Groups

    @Test func oneGroupPerPlannedEntryInOrder() throws {
        let job = job("Ин 3:16-18", "Притчи 9:1-2", "Ин 4:1")
        let deck = try job.build(with: resources()).deck
        #expect(deck.name == "Service")
        #expect(deck.groups.map(\.name) == ["Иоанна 3:16-18", "Притчи 9:1-2", "Иоанна 4:1"])
        #expect(deck.groups.map(\.entryID) == job.entries.map(\.id))
        #expect(deck.groups.map(\.layoutID) == ["regular", "regular", "regular"])
        #expect(deck.groups.map(runs) == [[[16, 17], [18]], [[1, 2]], [[1]]])
    }

    @Test func repeatedReferenceGivesTwoGroupsWithOwnEntryIDs() throws {
        let job = job("Ин 3:16", "Ин 3:16")
        let deck = try job.build(with: resources()).deck
        #expect(deck.groups.count == 2)
        #expect(deck.groups.map(\.name) == ["Иоанна 3:16", "Иоанна 3:16"])
        #expect(deck.groups.map(\.entryID) == job.entries.map(\.id))
        #expect(deck.groups[0].color != deck.groups[1].color)
    }

    @Test func breaksOnOneOfTwoEqualReferencesChangeOnlyThatGroup() throws {
        var job = job("Ин 3:16-18", "Ин 3:16-18")
        job.entries[1].overrides = [id(3, 17): .newSlide]
        let groups = try job.build(with: resources()).deck.groups
        #expect(runs(groups[0]) == [[16, 17], [18]])
        #expect(runs(groups[1]) == [[16], [17, 18]])
    }

    @Test func entryModeReplacesTheListsDefaultForThatEntryOnly() throws {
        var job = job("Ин 3:16-18", "Ин 3:16-18", "Ин 3:16-18")
        job.entries[1].mode = .onePerVerse
        #expect(try job.build(with: resources()).deck.groups.map(runs)
            == [[[16, 17], [18]], [[16], [17], [18]], [[16, 17], [18]]])

        job.mode = .onePerVerse
        job.entries[1].mode = .joinIfFits
        #expect(try job.build(with: resources()).deck.groups.map(runs)
            == [[[16], [17], [18]], [[16, 17], [18]], [[16], [17], [18]]])
    }

    @Test func listSettingsReachThePlanner() throws {
        var job = job("Ин 3:16-18")
        job.referenceMode = .passage
        job.showVerseNumbers = false
        job.mode = .onePerVerse
        let slides = try job.build(with: resources()).deck.groups[0].slides
        #expect(slides.map { $0.boxes["id-Reference"]?.text } == Array(repeating: BoxText(plain: "Иоанна 3:16-18"), count: 3))
        #expect(slides.allSatisfy { $0.boxes["id-bibleVerse"]!.text.segments.allSatisfy { $0.verseNumber == nil } })
    }

    @Test func referenceFollowsTextReachesThePlanner() throws {
        // A verse box 2 lines high (the fake's lines are 1 unit) with its reference right below:
        // one line of `И 3:16` leaves one empty, so the reference moves up by 1.
        func box(_ name: String, y: Double, height: Double) -> Box {
            Box(id: "id-" + name, name: name, frame: CGRect(x: 0, y: y, width: 100, height: height),
                style: BoxStyle(fontName: "Fake", fontSize: 10))
        }
        let theme = Theme(layouts: [
            Layout(id: "regular", name: "BibleVerses Regular", size: CGSize(width: 1920, height: 1080),
                   boxes: [box("bibleVerse", y: 10, height: 2), box("Reference", y: 12, height: 1)]),
        ])
        var job = job("Ин 3:16")
        let moved = try job.build(with: resources(theme: theme)).deck.groups[0].slides
        #expect(moved.map { $0.boxes["id-Reference"]?.frame } == [CGRect(x: 0, y: 11, width: 100, height: 1)])

        job.referenceFollowsText = false
        let kept = try job.build(with: resources(theme: theme)).deck.groups[0].slides
        #expect(kept.map { $0.boxes["id-Reference"]?.frame } == [nil])
    }

    @Test func translationNameReachesThePlannerButNotTheGroupNameOrLabel() throws {
        // Each language's reference box ends with its translation's short name (`one`, `two`).
        var job = job("Ин 3:16-17")
        job.showTranslationName = true
        let group = try job.build(with: resources([one, two])).deck.groups[0]
        #expect(group.slides.map { $0.boxes["id-reference_main"]?.text } == [BoxText(plain: "Иоанна 3:16-17 (one)")])
        #expect(group.slides.map { $0.boxes["id-reference_de"]?.text } == [BoxText(plain: "John 3:16-17 (two)")])
        #expect(group.name == "Иоанна 3:16-17")
        #expect(group.slides.map(\.label) == ["Иоанна 3:16-17"])
    }

    @Test func groupNameIsTheReferenceTextInLanguageOne() throws {
        let deck = try job("Ин 3:16-17").build(with: resources([one, two])).deck
        #expect(deck.groups.map(\.name) == ["Иоанна 3:16-17"])
    }

    // MARK: - Colors

    @Test func ownColorWinsAndDoesNotConsumeThePalette() throws {
        var job = job("Ин 3:16", "Ин 3:17", "Ин 3:18")
        job.entries[1].color = white
        let deck = try job.build(with: resources()).deck
        #expect(deck.groups.map(\.color) == [red, white, green])
    }

    @Test func paletteCyclesOverGroups() throws {
        // An entry that isn't planned has no group and takes no color.
        let job = job("Ин 3:16", "Ин 3:17", "Нет 1:1", "Ин 3:18", "Ин 3:19")
        let deck = try job.build(with: resources(palette: Palette(colors: [red, green]))).deck
        #expect(deck.groups.map(\.color) == [red, green, red, green])
    }

    @Test func emptyPaletteGivesGroupsWithoutColor() throws {
        let deck = try job("Ин 3:16").build(with: resources(palette: Palette(colors: []))).deck
        #expect(deck.groups.map(\.color) == [nil])
    }

    @Test func resourcesHaveTheirDefaults() throws {
        let resources = Job.Resources(sources: [one], theme: theme(), measurer: measurer)
        #expect(resources.palette == .standard)
        #expect(resources.presetForOneLanguage == .basicThemeSingle)
        #expect(resources.presetForTwoLanguages == .basicThemeDouble)
        #expect(resources.typedIn?.translation.id == "one")
    }

    @Test func noTranslationFailsTheBuild() {
        #expect(throws: Job.BuildError.noTranslation) {
            try job("Ин 3:16").build(with: resources([]))
        }
    }

    // MARK: - Results

    @Test func unreadEntryIsReportedAndLeftOut() throws {
        let job = job("Нет 3:16", "", "Ин 3:16; 4:1", "Ин")
        let output = try job.build(with: resources())
        #expect(output.deck.groups.isEmpty)
        #expect(output.results[job.entries[0].id] == .notRead(.bookNotFound(name: "Нет")))
        #expect(output.results[job.entries[1].id] == .notRead(.notAReference(.noNumbers, at: 0)))
        // Text that holds more than one entry is not one entry: reported with its first outcome.
        #expect(output.results[job.entries[2].id]
            == .notRead(.reference(Reference(book: john, spans: [Reference.Span(
                start: Reference.Point(chapter: 3, verse: 16), end: Reference.Point(chapter: 3, verse: 16))]))))
        #expect(output.results[job.entries[3].id] == .notRead(.notAReference(.noNumbers, at: 2)))
    }

    @Test func failedPassageIsReportedAndLeftOut() throws {
        let job = job("Ин 3:40", "Ин 9:1")
        let output = try job.build(with: resources())
        #expect(output.deck.groups.isEmpty)
        #expect(output.results[job.entries[0].id] == .failed(.noSuchVerse(book: "Иоанна", chapter: 3, verse: 40)))
        #expect(output.results[job.entries[1].id] == .failed(.noSuchChapter(book: "Иоанна", chapter: 9)))
    }

    @Test func aNumberingWithoutATableFailsEachEntry() throws {
        let other = translation("other", john: "John", proverbs: "Proverbs", tag: "O",
                                numbering: Numbering(scheme: "kjv", corrections: []))
        let job = job("Ин 3:16")
        let output = try job.build(with: resources([one, other]))
        #expect(output.deck.groups.isEmpty)
        #expect(output.results[job.entries[0].id] == .failed(.noNumberingTable(translation: "other", scheme: "kjv")))
    }

    @Test func othersStillBuild() throws {
        let job = job("Ин 3:16", "Нет 1:1", "Ин 3:40", "Притчи 9:1")
        let output = try job.build(with: resources())
        #expect(output.deck.groups.map(\.name) == ["Иоанна 3:16", "Притчи 9:1"])
        #expect(output.deck.groups.map(\.entryID) == [job.entries[0].id, job.entries[3].id])
        #expect(Set(output.results.keys) == Set(job.entries.map(\.id)))
        guard case .planned(let passage) = output.results[job.entries[3].id] else {
            Issue.record("Притчи 9:1 is not planned")
            return
        }
        #expect(passage.referenceText(translation: 0) == "Притчи 9:1")
    }

    // MARK: - Editing the list

    @Test func removingAnEntryKeepsTheOthersIDsAndSettings() throws {
        var job = job("Ин 3:16-18", "Ин 3:16-18", "Притчи 9:1")
        job.entries[1].overrides = [id(3, 17): .newSlide]
        job.entries[1].color = white
        job.entries[1].mode = .joinIfFits
        let kept = job.entries[1]
        job.entries.remove(at: 0)
        #expect(job.entries[0] == kept)
        let groups = try job.build(with: resources()).deck.groups
        #expect(groups[0].entryID == kept.id)
        #expect(groups[0].color == white)
        #expect(runs(groups[0]) == [[16], [17, 18]])
    }

    @Test func movingAnEntryMovesItsGroup() throws {
        var job = job("Ин 3:16-18", "Притчи 9:1")
        job.entries[0].overrides = [id(3, 17): .newSlide]
        job.entries[0].color = white
        job.entries.swapAt(0, 1)
        let groups = try job.build(with: resources()).deck.groups
        #expect(groups.map(\.name) == ["Притчи 9:1", "Иоанна 3:16-18"])
        #expect(groups.map(\.entryID) == job.entries.map(\.id))
        #expect(groups[1].color == white)
        #expect(runs(groups[1]) == [[16], [17, 18]])
    }

    // MARK: - The preset

    @Test func oneTranslationUsesTheSingleLanguagePreset() throws {
        let group = try job("Ин 3:16").build(with: resources([one])).deck.groups[0]
        #expect(group.layoutID == "regular")
        #expect(Set(group.slides[0].boxes.keys) == ["id-bibleVerse", "id-Reference"])
    }

    @Test func twoTranslationsUseTheTwoLanguagePreset() throws {
        let group = try job("Ин 3:16").build(with: resources([one, two])).deck.groups[0]
        #expect(group.layoutID == "double")
        #expect(Set(group.slides[0].boxes.keys) == ["id-bibleVerse_main", "id-reference_main", "id-bibleVerse_de", "id-reference_de"])
        #expect(group.slides[0].boxes["id-reference_de"]?.text == BoxText(plain: "John 3:16"))
    }

    /// Join if it fits, across both boxes: `¹⁶И 3:16 ¹⁷И 3:17` fits a verse box of two lines of 10,
    /// alone or as language 1's; language 2's verse box of one line doesn't hold `¹⁶J 3:16 ¹⁷J 3:17`.
    @Test func aVerseJoinsOnlyWhileBothLanguagesFit() throws {
        let narrow = FakeMeasurer(charactersPerLine: 10, linesPerBox: 2, perBoxName: [
            "reference_main": (100, 1), "reference_de": (100, 1), "bibleVerse_de": (10, 1),
        ])
        let job = job("Ин 3:16-17")
        #expect(try runs(job.build(with: resources([one], measurer: narrow)).deck.groups[0]) == [[16, 17]])
        #expect(try runs(job.build(with: resources([one, two], measurer: narrow)).deck.groups[0]) == [[16], [17]])
    }

    @Test func listCanBeTypedInTheSecondTranslation() throws {
        let resources = Job.Resources(sources: [one, two], typedIn: two, theme: theme(), measurer: measurer)
        let job = job("Ин 3:40")
        // The typed-in translation's own name for the book names the error.
        #expect(try job.build(with: resources).results[job.entries[0].id]
            == .failed(.noSuchVerse(book: "John", chapter: 3, verse: 40)))
    }

    // MARK: - Boxes and their slots

    @Test func boxSlotsGiveEachBoxOfThePresetInUseItsSlot() {
        #expect(resources([one]).boxSlots == [
            "id-bibleVerse": Slot(role: .verse, language: .first),
            "id-Reference": Slot(role: .reference, language: .first),
        ])
        #expect(resources([one, two]).boxSlots == [
            "id-bibleVerse_main": Slot(role: .verse, language: .first),
            "id-reference_main": Slot(role: .reference, language: .first),
            "id-bibleVerse_de": Slot(role: .verse, language: .second),
            "id-reference_de": Slot(role: .reference, language: .second),
        ])
        #expect(resources([one], theme: theme(layouts: ["double"])).boxSlots == [:])
    }

    @Test func boxLanguagesAreGivenOnlyForTwoSources() {
        #expect(resources([one]).boxLanguages == [:])
        #expect(resources([one, two]).boxLanguages == [
            "id-bibleVerse_main": .first, "id-reference_main": .first,
            "id-bibleVerse_de": .second, "id-reference_de": .second,
        ])
    }

    // MARK: - Problems of the theme

    @Test func themeWithoutTheLayoutFailsTheBuild() {
        #expect(throws: SlotPresetError.layoutNotFound(name: "BibleVerses Double Lang")) {
            try job("Ин 3:16").build(with: resources([one, two], theme: theme(layouts: ["regular"])))
        }
    }

    @Test func themeWithoutAPresetsBoxFailsTheBuild() {
        #expect(throws: SlotPresetError.boxNotFound(slot: Slot(role: .reference, language: .first),
                                                    name: "Reference", layout: "BibleVerses Regular")) {
            try job("Ин 3:16").build(with: resources(theme: theme(regularBoxes: ["bibleVerse"])))
        }
    }

    @Test func missingFontFailsTheBuild() {
        #expect(throws: StylerError.fontNotFound("No Such Font Anywhere")) {
            try job("Нет 1:1", "Ин 3:16").build(with: resources(theme: theme(font: "No Such Font Anywhere"),
                                                              measurer: TextKitMeasurer()))
        }
    }

    @Test func presetWithoutASecondLanguageFailsTheBuild() {
        var resources = resources([one, two])
        resources.presetForTwoLanguages = .basicThemeSingle
        #expect(throws: SlidePlannerError.noBox(Slot(role: .verse, language: .second))) {
            try job("Ин 3:16").build(with: resources)
        }
    }

    @Test func buildingTwiceGivesEqualOutput() throws {
        let job = job("Ин 3:16-18", "Нет 1:1", "Притчи 9:1-4")
        #expect(try job.build(with: resources()) == job.build(with: resources()))
    }
}
