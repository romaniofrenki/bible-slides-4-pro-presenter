extension Job.Resources {
    /// The group of the copyright notices of the translations that have one (online-sources
    /// design, "Attribution"): `© NIV, НРП`, nil when no source has a notice. It has no entry, a
    /// grey color and the layout of `preset`. Its slides are planned by `SlidePlanner` like a
    /// verse: one unit holding, in each language's verse box, that translation's notice with its
    /// line breaks as spaces (empty without one), no verse number and no reference, joining as
    /// many as fit, so a notice longer than its box runs on over more slides and never overflows.
    /// The notice slides are labeled `©`. Not part of the plan: whoever writes the deck appends it.
    ///
    /// - Throws: what `Job.build(with:)` throws for the same resources.
    public func attributionGroup() throws -> DeckGroup? {
        let noticed = sources.map(\.translation).filter { $0.attribution != nil }
        guard let typedIn = sources.first?.translation, !noticed.isEmpty else { return nil }
        let mapping = try preset.resolve(in: theme)
        // `resolve` found the layout and every box in this theme.
        let layout = theme.layout(id: mapping.layoutID)!
        let boxes = mapping.boxIDs.mapValues { layout.box(id: $0)! }

        let slides = try SlidePlanner.plan(noticePassage(typedIn: typedIn), input: Self.noticeInput,
                                           boxes: boxes, measurer: measurer)
        return DeckGroup(name: "© " + noticed.map(\.shortName).joined(separator: ", "), color: Self.grey,
                         layoutID: mapping.layoutID, slides: slides.map { DeckSlide(label: "©", boxes: $0.boxes, issues: $0.issues) })
    }

    private static let grey = RGBAColor(red: 128 / 255, green: 128 / 255, blue: 128 / 255, alpha: 1)

    /// No verse number, no reference.
    private static let noticeInput = SlidePlanInput(mode: .joinIfFits, referenceMode: .none, showVerseNumbers: false)

    /// A passage of one unit, its verse in each language the notice of that translation. The
    /// planner reads nothing of it but the text and the translations' count: its reference is
    /// never shown.
    private func noticePassage(typedIn: TranslationInfo) -> Passage {
        let book = Book.all[0]
        let location = VerseLocation(book: book, chapter: 1, verse: 0)
        let notices = sources.map { source in
            String((source.translation.attribution ?? "").map { $0.isNewline ? " " : $0 })
        }
        let id = VerseUnitID(translationID: typedIn.id, book: book.number, chapter: 1, verse: 0)
        return Passage(reference: .verses(book, 1, 1), typedIn: typedIn, translations: sources.map(\.translation),
                       bookNames: sources.map { _ in "" }, verseCounts: sources.map { _ in [] },
                       units: [VerseUnit(id: id, verses: notices.map { [.init(location: location, text: $0)] })])
    }
}
