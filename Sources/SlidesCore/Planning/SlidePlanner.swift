import CoreGraphics

/// Why a passage can't be planned into the given boxes.
public enum SlidePlannerError: ExplainedError, Equatable {
    /// The passage has a language that `boxes` has no box for in this slot.
    case noBox(Slot)
    /// The passage has more translations (this many) than a slide has languages.
    case tooManyTranslations(Int)

    public func sentence(themeFile: String) -> String {
        switch self {
        case .noBox(let slot):
            "\(Explanation.themeFile(themeFile)) can't be used: it has no box for the \(slot.role.rawValue) "
                + "in language \(slot.language.rawValue)"
        case .tooManyTranslations(let count): "a slide holds at most two languages, not \(count)"
        }
    }
}

/// Decides which verse units of a passage share a slide (SPL-1, SPL-2, SPL-3, SPL-4), cuts a unit too long
/// for an empty verse box into parts on slides of their own (SPL-5) or, filling slides, a unit
/// that doesn't join whole into a head on the slide and a rest after it (SPL-8), and gives each slide
/// its texts (OUT-8, OUT-9, OUT-10), its label (OUT-7), a `Fit` per box and its issues. No state,
/// no side effects: the same passage, input, boxes and measurer always give the same slides.
public enum SlidePlanner {
    /// - Parameters:
    ///   - boxes: the layout's box for each slot. Translation 1 fills the language-1 slots,
    ///     translation 2 the language-2 slots; both the verse and the reference slot of every
    ///     language the passage has must be there.
    /// - Throws: `SlidePlannerError` when a slot is missing; the measurer's error.
    public static func plan(_ passage: Passage, input: SlidePlanInput, boxes: [Slot: Box],
                            measurer: any Measurer) throws -> [DeckSlide] {
        let planner = try Planner(passage: passage, input: input, languages: try languages(of: passage, in: boxes),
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

/// The units on one slide: a run of consecutive units, the first of which may be a part of a
/// cut unit (SPL-5, SPL-8), and the last a cut unit's head (SPL-8).
private struct Run {
    var units: Range<Int>
    /// The first unit's part: its verse box text in each language; nil for the whole unit.
    var firstPart: [BoxText]?
    /// The last unit's head, when it isn't also the first unit: its verse box text in each
    /// language; nil for the whole unit.
    var lastPart: [BoxText]?
    /// Whether a later part of the last unit follows on the next slide: a head, a first or a
    /// middle part.
    var partsFollow = false
}

/// The slide being filled: the next unit may still join it.
private struct OpenSlide {
    var run: Run
    var slide: DeckSlide
}

private struct Planner {
    let passage: Passage
    let input: SlidePlanInput
    let languages: [Language]
    let measurer: any Measurer
    /// In `joinOneLiners` (SPL-3), per unit: whether it is one line alone in the verse box of every
    /// language that has a verse for it. Empty in the other modes, which never measure a unit alone.
    private(set) var oneLine: [Bool] = []

    init(passage: Passage, input: SlidePlanInput, languages: [Language], measurer: any Measurer) throws {
        self.passage = passage
        self.input = input
        self.languages = languages
        self.measurer = measurer
        guard input.mode == .joinOneLiners else { return }
        oneLine = try passage.units.map { unit in
            try languages.allSatisfy { language in
                try unit.verses[language.index].isEmpty
                    || measurer.measure(BoxText(segments(of: unit, in: language)), in: language.verse).lines <= 1
            }
        }
    }

    /// Walks the units in order: each one joins the open slide or starts its own slides.
    func slides() throws -> [DeckSlide] {
        guard !passage.units.isEmpty else { return [] }
        var (slides, open) = try ownSlides(0)
        for index in passage.units.indices.dropFirst() {
            if let joined = try join(index, to: open) {
                slides += joined.finished
                open = joined.open
                continue
            }
            let own = try ownSlides(index)
            slides += [open.slide] + own.finished
            open = own.open
        }
        return slides + [open.slide]
    }

    /// The slides of a unit that starts a slide: one, or one per part when it doesn't fit an
    /// empty verse box and can be cut (SPL-5). All but the last are finished: nothing joins a
    /// first or middle part.
    private func ownSlides(_ index: Int) throws -> (finished: [DeckSlide], open: OpenSlide) {
        let whole = Run(units: index..<(index + 1))
        let slide = try slide(whole)
        guard !versesFit(on: slide),
              let parts = try VerseSplitter.parts(of: passage.units[index], verseBoxes: languages.map(\.verse),
                                                  showVerseNumbers: input.showVerseNumbers, measurer: measurer)
        else { return ([], OpenSlide(run: whole, slide: slide)) }
        return try partSlides(index, parts: parts, from: 0)
    }

    /// The slides of unit `index`'s parts from `first` on, each a slide of its own; the last is open.
    private func partSlides(_ index: Int, parts: [[BoxText]], from first: Int) throws
        -> (finished: [DeckSlide], open: OpenSlide) {
        let slides = try parts[0].indices.dropFirst(first).map { part in
            let run = Run(units: index..<(index + 1), firstPart: parts.map { $0[part] }, partsFollow: part < parts[0].count - 1)
            return OpenSlide(run: run, slide: try self.slide(run))
        }
        return (slides.dropLast().map(\.slide), slides[slides.count - 1])
    }

    /// Unit `index` on the open slide, when it joins it or fills it: the slides finished on the
    /// way (the open one, filled, and a rest's first parts) and the slide left open. The
    /// overrides first, then the mode.
    private func join(_ index: Int, to open: OpenSlide) throws -> (finished: [DeckSlide], open: OpenSlide)? {
        var run = open.run
        run.units = run.units.lowerBound..<(index + 1)
        switch step(before: index, on: open.run) {
        case .breaks:
            return nil
        case .joinsIfItFits:
            let candidate = try slide(run)
            return fitting(candidate, current: open.slide) ? ([], OpenSlide(run: run, slide: candidate)) : nil
        case .fills:
            let candidate = try slide(run)
            return try fitting(candidate, current: open.slide) ? ([], OpenSlide(run: run, slide: candidate)) : fill(index, on: open)
        case .joins:
            // Forced, unless the unit is one to split: then the mode plans it, which starts it on a
            // slide of its own, or, filling slides, puts its head on this one when one fits.
            let candidate = try slide(run)
            if try versesFit(on: candidate) || ownSlides(index).finished.isEmpty { return ([], OpenSlide(run: run, slide: candidate)) }
            return input.mode == .fillSlides ? try fill(index, on: open) : nil
        }
    }

    /// Unit `index` cut to fill the open slide (SPL-8): its head ends the slide, its rest starts
    /// the next as SPL-5 starts a unit, and the rest's last part is left open. Nil when there is
    /// no head, or, in reference mode `slide`, the reference box would stop fitting with the unit.
    private func fill(_ index: Int, on open: OpenSlide) throws -> (finished: [DeckSlide], open: OpenSlide)? {
        let earlier = languages.map { open.slide.boxes[$0.verse.id]?.text ?? .empty }
        guard let parts = try VerseSplitter.fill(passage.units[index], after: earlier, verseBoxes: languages.map(\.verse),
                                                 showVerseNumbers: input.showVerseNumbers, measurer: measurer)
        else { return nil }
        let run = Run(units: open.run.units.lowerBound..<(index + 1), firstPart: open.run.firstPart,
                      lastPart: parts.map { $0[0] }, partsFollow: true)
        let head = try slide(run)
        guard fitting(head, current: open.slide) else { return nil }
        let rest = try partSlides(index, parts: parts, from: 1)
        return ([head] + rest.finished, rest.open)
    }

    private enum Step { case breaks, joins, joinsIfItFits, fills }

    /// What happens before unit `index`, with `run` on the open slide: the overrides first, then
    /// the mode. In `joinOneLiners` the unit may join only when it and every unit on the slide is
    /// one line; the last part of a cut unit isn't, so nothing joins it.
    private func step(before index: Int, on run: Run) -> Step {
        let override = input.overrides[passage.units[index].id]
        if override == .newSlide || override == .alone || input.overrides[passage.units[index - 1].id] == .alone {
            return .breaks
        }
        if override == .joinPrevious { return .joins }
        switch input.mode {
        case .onePerVerse: return .breaks
        case .joinIfFits: return .joinsIfItFits
        case .joinOneLiners:
            let oneLiners = run.firstPart == nil && oneLine[index] && run.units.allSatisfy { oneLine[$0] }
            return oneLiners ? .joinsIfItFits : .breaks
        case .fillSlides: return .fills
        }
    }

    /// Whether the unit joins (SPL-2): every verse box fits, and, in reference mode `slide`, no
    /// reference box that fits without the unit stops fitting with it. In the other modes the
    /// reference text doesn't depend on the slide's units (the whole passage's, or empty), so it
    /// never stops a join.
    private func fitting(_ candidate: DeckSlide, current: DeckSlide) -> Bool {
        versesFit(on: candidate) && (input.referenceMode != .slide || languages.allSatisfy { language in
            !fits(language.reference, on: current) || fits(language.reference, on: candidate)
        })
    }

    private func versesFit(on slide: DeckSlide) -> Bool {
        languages.allSatisfy { fits($0.verse, on: slide) }
    }

    private func fits(_ box: Box, on slide: DeckSlide) -> Bool {
        slide.boxes[box.id]?.fit?.fits ?? true
    }

    /// The slide of a run: every language's boxes filled and measured, and its issues in the
    /// slots' order (language 1 first; per language the verse box, then the reference box).
    private func slide(_ run: Run) throws -> DeckSlide {
        let units = passage.units[run.units]
        var boxes: [Box.ID: DeckBox] = [:]
        var issues: [SlideIssue] = []
        for language in languages {
            // Every unit has a segment, so any verse box lists the slide's units in order; a unit
            // without a verse in this language gets an empty one that draws nothing.
            let verses = BoxText(units.enumerated().flatMap { offset, unit in
                if offset == 0, let part = run.firstPart { return part[language.index].segments }
                if offset == units.count - 1, let part = run.lastPart { return part[language.index].segments }
                return segments(of: unit, in: language)
            })
            let missesAVerse = units.contains { $0.verses[language.index].isEmpty }
            let holdsAPart = verses.segments.contains { $0.part != nil }
            let reference = referenceText(run, language: language.index)
            for (box, text) in [(language.verse, verses), (language.reference, reference)] {
                let fit = try measurer.measure(text, in: box)
                boxes[box.id] = DeckBox(text: text, fit: fit)
                if !fit.fits { issues.append(SlideIssue(kind: .overflow, boxID: box.id)) }
                if fit.tight { issues.append(SlideIssue(kind: .tight, boxID: box.id)) }
                guard box.id == language.verse.id else { continue }
                if missesAVerse { issues.append(SlideIssue(kind: .noCounterpart, boxID: box.id)) }
                if holdsAPart { issues.append(SlideIssue(kind: .split, boxID: box.id)) }
            }
            // The reference box was measured in its own size: moving it changes no fit. An empty
            // one stays.
            if input.referenceFollowsText, reference != .empty, let fit = boxes[language.verse.id]?.fit {
                boxes[language.reference.id]?.frame = referenceFrame(language, verseFit: fit)
            }
        }
        return DeckSlide(label: label(run.units), boxes: boxes, issues: issues)
    }

    /// A whole unit's segments in a language's verse box: one per verse, with its number when
    /// numbers are on (a Psalm's title, verse 0, never has one), or one empty segment, which draws
    /// nothing, when the language has no verse for it.
    private func segments(of unit: VerseUnit, in language: Language) -> [BoxText.Segment] {
        let verses = unit.verses[language.index]
        guard !verses.isEmpty else { return [BoxText.Segment(text: "", unitID: unit.id)] }
        return verses.map { verse in
            BoxText.Segment(text: verse.text,
                            verseNumber: input.showVerseNumbers && verse.location.verse != 0 ? verse.location.verse : nil,
                            unitID: unit.id)
        }
    }

    /// Where a language's reference box goes when it follows its verse text (OUT-18): up by the
    /// lines the verse box leaves empty, times the line height, both from the slide's own fit.
    /// The line height is the fit's height over its lines; the lines the box holds are its height
    /// less its top and bottom margins over that, rounded down. The canvas's y axis grows
    /// downwards, so "up" is a smaller y. The box keeps its x and size, never moves below its
    /// place in the layout and never above the verse box's top. Nil, the layout's frame, when
    /// nothing moves: the reference box isn't under its verse box (its top above the verse box's
    /// middle: beside it, above it or in its upper half), or the verse box is empty, not
    /// top-aligned, shrinks its text, or is full.
    private func referenceFrame(_ language: Language, verseFit fit: Fit) -> CGRect? {
        let verse = language.verse, layout = language.reference.frame
        guard layout.minY >= verse.frame.midY, fit.lines > 0, verse.style.verticalAlignment == .top,
              !verse.style.shrinksTextToFit else { return nil }
        let lineHeight = fit.height / Double(fit.lines)
        let room = verse.frame.height - verse.style.margins.top - verse.style.margins.bottom
        let emptyLines = max(0, (room / lineHeight).rounded(.down) - Double(fit.lines))
        let y = min(layout.origin.y, max(verse.frame.origin.y, layout.origin.y - emptyLines * lineHeight))
        guard y != layout.origin.y else { return nil }
        return CGRect(origin: CGPoint(x: layout.origin.x, y: y), size: layout.size)
    }

    /// The slide's own reference text in language 1, or in the first language that has a verse
    /// on the slide (a list typed in language 2's numbering can give a unit only it has).
    private func label(_ run: Range<Int>) -> String {
        languages.lazy.map { passage.referenceText(forUnits: run, translation: $0.index) }
            .first { !$0.isEmpty } ?? ""
    }

    /// The reference box's text in a language (OUT-8, OUT-9): the slide's own verses, the whole
    /// passage's, the whole passage's on the passage's last slide only, or none. In `last` the
    /// last slide is the one with the last unit, or with its last part when it is cut. With
    /// `showTranslationName` a reference ends with its translation's name (OUT-13); an empty one
    /// stays empty.
    private func referenceText(_ run: Run, language index: Int) -> BoxText {
        let endsPassage = run.units.upperBound == passage.units.count && !run.partsFollow
        let text = switch input.referenceMode {
        case .slide: passage.referenceText(forUnits: run.units, translation: index)
        case .passage: passage.referenceText(translation: index)
        case .last: endsPassage ? passage.referenceText(translation: index) : ""
        case .none: ""
        }
        guard !text.isEmpty else { return .empty }
        return BoxText(plain: input.showTranslationName ? text + passage.translations[index].nameAfterReference : text)
    }
}
