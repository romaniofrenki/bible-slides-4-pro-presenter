/// Why a passage can't be planned into the given boxes.
public enum SlidePlannerError: Error, Equatable {
    /// The passage has a language that `boxes` has no box for in this slot.
    case noBox(Slot)
    /// The passage has more translations (this many) than a slide has languages.
    case tooManyTranslations(Int)
}

/// Decides which verse units of a passage share a slide (SPL-1, SPL-2, SPL-4), and gives each slide
/// its texts (OUT-8, OUT-10), its label (OUT-7), a `Fit` per box and its issues. No state, no side
/// effects: the same passage, input, boxes and measurer always give the same slides.
public enum SlidePlanner {
    /// - Parameters:
    ///   - boxes: the layout's box for each slot. Translation 1 fills the language-1 slots,
    ///     translation 2 the language-2 slots; both the verse and the reference slot of every
    ///     language the passage has must be there.
    /// - Throws: `SlidePlannerError` when a slot is missing; the measurer's error.
    public static func plan(_ passage: Passage, input: SlidePlanInput, boxes: [Slot: Box],
                            measurer: any Measurer) throws -> [DeckSlide] {
        let planner = Planner(passage: passage, input: input, languages: try languages(of: passage, in: boxes),
                              measurer: measurer)
        return try planner.slides()
    }

    private static func languages(of passage: Passage, in boxes: [Slot: Box]) throws(SlidePlannerError) -> [Language] {
        try passage.translations.indices.map { index throws(SlidePlannerError) in
            guard let language = Slot.Language(rawValue: index + 1) else {
                throw .tooManyTranslations(passage.translations.count)
            }
            func box(_ role: Slot.Role) throws(SlidePlannerError) -> Box {
                let slot = Slot(role: role, language: language)
                guard let box = boxes[slot] else { throw .noBox(slot) }
                return box
            }
            return Language(index: index, verse: try box(.verse), reference: try box(.reference))
        }
    }
}

/// One language of the slides: its translation's index in the passage and its two boxes.
private struct Language {
    var index: Int
    var verse: Box
    var reference: Box
}

private struct Planner {
    let passage: Passage
    let input: SlidePlanInput
    let languages: [Language]
    let measurer: any Measurer

    /// Walks the units in order: each one starts a new slide or joins the current one.
    func slides() throws -> [DeckSlide] {
        guard !passage.units.isEmpty else { return [] }
        var slides: [DeckSlide] = []
        var start = 0
        var current = try slide(0..<1)
        for index in passage.units.indices.dropFirst() {
            let candidate = try slide(start..<(index + 1))
            if joins(index, candidate: candidate, current: current) {
                current = candidate
            } else {
                slides.append(current)
                start = index
                current = try slide(index..<(index + 1))
            }
        }
        return slides + [current]
    }

    /// Whether unit `index` joins the slide before it: the overrides first, then the mode.
    private func joins(_ index: Int, candidate: DeckSlide, current: DeckSlide) -> Bool {
        let override = input.overrides[passage.units[index].id]
        if override == .newSlide || override == .alone || input.overrides[passage.units[index - 1].id] == .alone {
            return false
        }
        if override == .joinPrevious { return true }
        switch input.mode {
        case .onePerVerse:
            return false
        case .joinIfFits:
            // Every verse box fits, and no reference box that fits without the unit stops fitting
            // with it. A reference box only changes with the slide in reference mode `slide`.
            return languages.allSatisfy { language in
                fits(language.verse, on: candidate)
                    && (input.referenceMode != .slide || !fits(language.reference, on: current)
                        || fits(language.reference, on: candidate))
            }
        }
    }

    private func fits(_ box: Box, on slide: DeckSlide) -> Bool {
        slide.boxes[box.id]?.fit?.fits ?? true
    }

    /// The slide of a run of units: every language's boxes filled and measured, and its issues.
    private func slide(_ run: Range<Int>) throws -> DeckSlide {
        let units = passage.units[run]
        var boxes: [Box.ID: DeckBox] = [:]
        var issues: [SlideIssue] = []
        for language in languages {
            let verses = BoxText(units.flatMap { unit in
                unit.verses[language.index].map { verse in
                    BoxText.Segment(text: verse.text,
                                    verseNumber: input.showVerseNumbers && verse.location.verse != 0 ? verse.location.verse : nil,
                                    unitID: unit.id)
                }
            })
            let reference = referenceText(run, language: language.index)
            for (box, text) in [(language.verse, verses), (language.reference, reference)] {
                let fit = try measurer.measure(text, in: box)
                boxes[box.id] = DeckBox(text: text, fit: fit)
                if !fit.fits { issues.append(SlideIssue(kind: .overflow, boxID: box.id)) }
                if fit.tight { issues.append(SlideIssue(kind: .tight, boxID: box.id)) }
            }
            if units.contains(where: { $0.verses[language.index].isEmpty }) {
                issues.append(SlideIssue(kind: .noCounterpart, boxID: language.verse.id))
            }
        }
        return DeckSlide(label: passage.referenceText(forUnits: run, translation: 0), boxes: boxes, issues: issues)
    }

    private func referenceText(_ run: Range<Int>, language index: Int) -> BoxText {
        let text = switch input.referenceMode {
        case .slide: passage.referenceText(forUnits: run, translation: index)
        case .passage: passage.referenceText(translation: index)
        }
        return text.isEmpty ? .empty : BoxText(plain: text)
    }
}
