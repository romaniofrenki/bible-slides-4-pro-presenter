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
            let joined: DeckSlide? = switch step(before: index) {
            case .breaks: nil
            case .joins: try slide(start..<(index + 1))
            case .joinsIfItFits: try fitting(slide(start..<(index + 1)), current: current)
            }
            if let joined {
                current = joined
            } else {
                slides.append(current)
                start = index
                current = try slide(index..<(index + 1))
            }
        }
        return slides + [current]
    }

    private enum Step { case breaks, joins, joinsIfItFits }

    /// What happens before unit `index`: the overrides first, then the mode.
    private func step(before index: Int) -> Step {
        let override = input.overrides[passage.units[index].id]
        if override == .newSlide || override == .alone || input.overrides[passage.units[index - 1].id] == .alone {
            return .breaks
        }
        if override == .joinPrevious { return .joins }
        switch input.mode {
        case .onePerVerse: return .breaks
        case .joinIfFits: return .joinsIfItFits
        }
    }

    /// The slide with the unit added when it joins (SPL-2): every verse box fits, and no reference
    /// box that fits without the unit stops fitting with it. Reference mode `passage` needs no
    /// case of its own: its text is the same with and without the unit.
    private func fitting(_ candidate: DeckSlide, current: DeckSlide) -> DeckSlide? {
        let joins = languages.allSatisfy { language in
            fits(language.verse, on: candidate)
                && (!fits(language.reference, on: current) || fits(language.reference, on: candidate))
        }
        return joins ? candidate : nil
    }

    private func fits(_ box: Box, on slide: DeckSlide) -> Bool {
        slide.boxes[box.id]?.fit?.fits ?? true
    }

    /// The slide of a run of units: every language's boxes filled and measured, and its issues
    /// in the slots' order (language 1 first; per language the verse box, then the reference box).
    private func slide(_ run: Range<Int>) throws -> DeckSlide {
        let units = passage.units[run]
        var boxes: [Box.ID: DeckBox] = [:]
        var issues: [SlideIssue] = []
        for language in languages {
            // Every unit has a segment, so any verse box lists the slide's units in order; a unit
            // without a verse in this language gets an empty one that draws nothing.
            let verses = BoxText(units.flatMap { unit in
                let verses = unit.verses[language.index]
                guard !verses.isEmpty else { return [BoxText.Segment(text: "", unitID: unit.id)] }
                return verses.map { verse in
                    BoxText.Segment(text: verse.text,
                                    verseNumber: input.showVerseNumbers && verse.location.verse != 0 ? verse.location.verse : nil,
                                    unitID: unit.id)
                }
            })
            let missesAVerse = units.contains { $0.verses[language.index].isEmpty }
            for (box, text) in [(language.verse, verses), (language.reference, referenceText(run, language: language.index))] {
                let fit = try measurer.measure(text, in: box)
                boxes[box.id] = DeckBox(text: text, fit: fit)
                if !fit.fits { issues.append(SlideIssue(kind: .overflow, boxID: box.id)) }
                if fit.tight { issues.append(SlideIssue(kind: .tight, boxID: box.id)) }
                if box.id == language.verse.id, missesAVerse {
                    issues.append(SlideIssue(kind: .noCounterpart, boxID: box.id))
                }
            }
        }
        return DeckSlide(label: label(run), boxes: boxes, issues: issues)
    }

    /// The slide's own reference text in language 1, or in the first language that has a verse
    /// on the slide (a list typed in language 2's numbering can give a unit only it has).
    private func label(_ run: Range<Int>) -> String {
        languages.lazy.map { passage.referenceText(forUnits: run, translation: $0.index) }
            .first { !$0.isEmpty } ?? ""
    }

    private func referenceText(_ run: Range<Int>, language index: Int) -> BoxText {
        let text = switch input.referenceMode {
        case .slide: passage.referenceText(forUnits: run, translation: index)
        case .passage: passage.referenceText(translation: index)
        }
        return text.isEmpty ? .empty : BoxText(plain: text)
    }
}
