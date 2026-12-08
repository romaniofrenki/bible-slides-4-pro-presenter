import Foundation
import SlidesCore

/// One thing that most likely needs editing (PRV-2, IN-6): an entry that needs attention (not
/// read, or not found), a slide that overflows, or a slide with a verse without a counterpart. A
/// slide with two of these is one issue.
public struct ListIssue: Equatable, Sendable {
    /// Where it is: the entry's row, or the slide.
    public var place: ListPlace
    /// The entry as typed, or the slide's label.
    public var text: String
    /// Why, in one sentence: the entry's review sentence, or the slide's first issue mark (an
    /// overflow before no counterpart) as the large slide words it.
    public var sentence: String
    /// The entry's place in the list, and the slide's in its group (-1 for the entry itself): the
    /// order `Next Issue` goes in.
    let order: (entry: Int, slide: Int)

    public static func == (lhs: ListIssue, rhs: ListIssue) -> Bool {
        lhs.place == rhs.place && lhs.text == rhs.text && lhs.sentence == rhs.sentence
    }
}

extension AppModel {
    /// Every issue of the list, in list order. The toolbar's count, `Next Issue` and the Export
    /// sheet's "Before you save" all read it. A tight fit and a part of a verse are marks on the
    /// slides, and aren't issues. Empty until a plan is applied.
    public var issues: [ListIssue] {
        guard let output else { return [] }
        let rows = Dictionary(uniqueKeysWithValues: reviewRows.map { ($0.id, $0) })
        let languages = boxLanguages
        var issues: [ListIssue] = []
        for (index, entry) in workspace.job.entries.enumerated() {
            if let row = rows[entry.id], row.needsAttention {
                issues.append(ListIssue(place: .entry(entry.id), text: row.text, sentence: row.result ?? "", order: (index, -1)))
                continue
            }
            for group in output.deck.groups where group.entryID == entry.id {
                let layout = theme?.theme.layout(id: group.layoutID)
                for (slideIndex, slide) in group.slides.enumerated() {
                    guard let issue = slide.issues.first(where: { $0.kind == .overflow })
                            ?? slide.issues.first(where: { $0.kind == .noCounterpart }) else { continue }
                    let id = PreviewSlide.ID(entry: entry.id, index: slideIndex)
                    let marks = preview.slide(id)?.marks.marks ?? []
                    // Without the preview's slide, the core's sentence.
                    let sentence = marks.first { $0.issue == issue.kind }?.label
                        ?? issue.sentence(in: layout, languages: languages).capitalizedSentence
                    issues.append(ListIssue(place: .slide(entry: entry.id, index: slideIndex), text: slide.label,
                                        sentence: sentence, order: (index, slideIndex)))
                }
            }
        }
        return issues
    }

    /// `1 issue`, `2 issues`; nil when there is none: the toolbar's count, the number of places
    /// `Next Issue` stops at.
    public var issueText: String? {
        switch issues.count {
        case 0: nil
        case 1: "1 issue"
        case let count: "\(count) issues"
        }
    }
}
