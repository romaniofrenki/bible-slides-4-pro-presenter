import AppKit
import ProPresenterSchema
import SwiftProtobuf

/// One problem the validator finds in a presentation's bytes, with the group and slide it
/// is in when it is in one.
public struct ProPresentationIssue: Equatable, Sendable, CustomStringConvertible {
    public enum Kind: Equatable, Sendable {
        /// The bytes don't decode as a presentation.
        case undecodable
        /// A field the schema doesn't know, by its path from the presentation (`cues.999`).
        case unknownFields(path: String)
        /// A cue's wrapper differs from the cues ProPresenter's Bible panel makes: the field
        /// paths it lacks and the ones it has beyond them, from the cue.
        case cueShape(missing: [String], extra: [String])
        /// A slide is a copy of none of the theme file's layouts.
        case slideMatchesNoLayout
        /// A UUID used more than once.
        case duplicateUUID(String)
        /// A box (by element name) whose RTF doesn't parse.
        case unreadableRTF(box: String)
    }

    public var kind: Kind
    /// The group's name.
    public var group: String?
    /// The slide's number within its group, from 1.
    public var slide: Int?

    public init(kind: Kind, group: String?, slide: Int?) {
        self.kind = kind
        self.group = group
        self.slide = slide
    }

    public var description: String {
        let place = [group.map { "group \"\($0)\"" }, slide.map { "slide \($0)" }].compactMap { $0 }
        let problem = switch kind {
        case .undecodable: "the file can't be read as a presentation"
        case .unknownFields(let path): "unknown field \(path)"
        case .cueShape(let missing, let extra):
            "the cue differs from ProPresenter's Bible cues (missing: \(missing.joined(separator: ", ")); extra: \(extra.joined(separator: ", ")))"
        case .slideMatchesNoLayout: "the slide is a copy of no layout of the theme"
        case .duplicateUUID(let id): "UUID \(id) is used more than once"
        case .unreadableRTF(let box): "the text of box \"\(box)\" is not readable RTF"
        }
        return place.isEmpty ? problem : "\(place.joined(separator: ", ")): \(problem)"
    }
}

extension ProPresentationFile {
    /// Everything wrong with `data` as a presentation over the layouts of `themeFile`:
    ///
    /// - it doesn't decode (then that is the only issue);
    /// - a field the schema doesn't know, anywhere;
    /// - a cue whose wrapper has other field paths than ProPresenter's Bible-panel cues;
    /// - a slide that, its UUIDs, text and frames aside, is a copy of none of the theme's layouts;
    /// - a UUID of the presentation, a group, cue, action, slide or element used twice;
    /// - RTF that doesn't parse (an empty text's RTF is fine).
    ///
    /// Issues come in file order: the presentation's own, then each group's slides.
    public static func issues(in data: Data, themeFile: ProThemeFile) -> [ProPresentationIssue] {
        guard let presentation = try? RVData_Presentation(serializedBytes: data) else {
            return [ProPresentationIssue(kind: .undecodable, group: nil, slide: nil)]
        }
        var validator = Validator(themeFile: themeFile)
        validator.check(presentation)
        return validator.issues
    }
}

/// One run of the checks over a decoded presentation.
private struct Validator {
    private let layouts: [RVData_Slide]
    private var seenUUIDs = Set<String>()
    private(set) var issues: [ProPresentationIssue] = []

    init(themeFile: ProThemeFile) {
        layouts = themeFile.document.slides.map { SlideCopier.normalized($0.baseSlide) }
    }

    mutating func check(_ presentation: RVData_Presentation) {
        var outside = presentation
        outside.cues = []
        reportUnknownFields(in: outside, prefix: "", group: nil, slide: nil)
        claim(presentation.uuid.string, group: nil, slide: nil)

        let cues = Dictionary(presentation.cues.map { ($0.uuid.string, $0) }, uniquingKeysWith: { first, _ in first })
        var placed = Set<String>()
        for cueGroup in presentation.cueGroups {
            let name = cueGroup.group.name
            claim(cueGroup.group.uuid.string, group: name, slide: nil)
            for (index, id) in cueGroup.cueIdentifiers.enumerated() {
                guard let cue = cues[id.string], placed.insert(id.string).inserted else { continue }
                check(cue, group: name, slide: index + 1)
            }
        }
        // Cues no group shows are still in the file.
        for cue in presentation.cues where placed.insert(cue.uuid.string).inserted {
            check(cue, group: nil, slide: nil)
        }
    }

    private mutating func check(_ cue: RVData_Cue, group: String?, slide number: Int?) {
        reportUnknownFields(in: cue, prefix: "cues.", group: group, slide: number)
        let shape = BibleCueShape.differences(of: cue)
        if !shape.missing.isEmpty || !shape.extra.isEmpty {
            report(.cueShape(missing: shape.missing, extra: shape.extra), group: group, slide: number)
        }
        claim(cue.uuid.string, group: group, slide: number)
        for action in cue.actions {
            claim(action.uuid.string, group: group, slide: number)
            guard action.slide.presentation.hasBaseSlide else { continue }
            let slide = action.slide.presentation.baseSlide
            if !layouts.contains(SlideCopier.normalized(slide)) {
                report(.slideMatchesNoLayout, group: group, slide: number)
            }
            claim(slide.uuid.string, group: group, slide: number)
            for element in slide.elements.map(\.element) {
                claim(element.uuid.string, group: group, slide: number)
                let rtf = element.text.rtfData
                if !rtf.isEmpty, NSAttributedString(rtf: rtf, documentAttributes: nil) == nil {
                    report(.unreadableRTF(box: element.name), group: group, slide: number)
                }
            }
        }
    }

    private mutating func reportUnknownFields(in message: some Message, prefix: String, group: String?, slide: Int?) {
        for path in FieldPaths.of(message).filter(FieldPaths.isUnknown).sorted() {
            // Only the first unknown step: everything below it is unknown too.
            let components = path.split(separator: ".")
            guard components.dropLast().allSatisfy({ !$0.allSatisfy(\.isNumber) }) else { continue }
            report(.unknownFields(path: prefix + path), group: group, slide: slide)
        }
    }

    /// Records a UUID, and reports it the second time it is used.
    private mutating func claim(_ id: String, group: String?, slide: Int?) {
        guard !id.isEmpty else { return }
        if !seenUUIDs.insert(id).inserted {
            report(.duplicateUUID(id), group: group, slide: slide)
        }
    }

    private mutating func report(_ kind: ProPresentationIssue.Kind, group: String?, slide: Int?) {
        issues.append(ProPresentationIssue(kind: kind, group: group, slide: slide))
    }
}
