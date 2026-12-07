import AppKit
import ProPresenterSchema
import SlidesCore
import SwiftProtobuf

/// Writes a `Deck` as a ProPresenter presentation (`rv.data.Presentation`), the way
/// ProPresenter's Bible panel builds its own slides: each slide is a copy of its layout from
/// the theme file, with fresh UUIDs and only the text and frames the deck sets changed.
public enum ProPresentationFile {
    /// The `.pro` bytes of `deck` over the layouts of `themeFile`.
    ///
    /// The bytes are checked with `issues(in:themeFile:)` before they are returned; any issue
    /// throws `ProPresentationFileError.invalid` instead.
    ///
    /// `makeUUID` gives every new UUID (presentation, groups, cues, actions, slides, elements);
    /// tests pass a counter to tell them apart from the theme's.
    public static func data(
        for deck: Deck, themeFile: ProThemeFile, makeUUID: () -> UUID = { UUID() }
    ) throws -> Data {
        var presentation = RVData_Presentation()
        presentation.applicationInfo = .stamp
        presentation.uuid = RVData_UUID(makeUUID())
        presentation.name = deck.name
        presentation.background.color.alpha = 1
        presentation.chordChart.platform = .macos
        for group in deck.groups {
            let copier = try SlideCopier(layoutID: group.layoutID, themeFile: themeFile)
            var cueGroup = RVData_Presentation.CueGroup()
            // No application_group_identifier: groups with the same name stay independent.
            cueGroup.group.uuid = RVData_UUID(makeUUID())
            cueGroup.group.name = group.name
            if let color = group.color {
                cueGroup.group.color = RVData_Color(color)
            }
            cueGroup.group.hotKey = RVData_HotKey()
            for slide in group.slides {
                let copy = try copier.copy(with: slide.boxes, makeUUID: makeUUID)
                let cue = cue(label: slide.label, slide: copy, makeUUID: makeUUID)
                cueGroup.cueIdentifiers.append(cue.uuid)
                presentation.cues.append(cue)
            }
            presentation.cueGroups.append(cueGroup)
        }
        presentation.ccli = RVData_Presentation.CCLI()
        presentation.timeline.duration = 300
        let data = try presentation.serializedData()
        // No caller has a reason to get unchecked bytes: a bad file costs the most in ProPresenter.
        let issues = issues(in: data, themeFile: themeFile)
        guard issues.isEmpty else { throw ProPresentationFileError.invalid(issues) }
        return data
    }

    /// The cue around one slide, with the fields of a cue ProPresenter's Bible panel makes:
    /// one slide action that carries the label.
    private static func cue(label: String, slide: RVData_Slide, makeUUID: () -> UUID) -> RVData_Cue {
        var action = RVData_Action()
        action.uuid = RVData_UUID(makeUUID())
        action.label.text = label
        action.isEnabled = true
        action.type = .presentationSlide
        var presentationSlide = RVData_PresentationSlide()
        presentationSlide.baseSlide = slide
        presentationSlide.chordChart.platform = .macos
        action.slide.presentation = presentationSlide

        var cue = RVData_Cue()
        cue.uuid = RVData_UUID(makeUUID())
        cue.completionActionType = .last
        cue.hotKey = RVData_HotKey()
        cue.actions = [action]
        cue.isEnabled = true
        return cue
    }
}

public enum ProPresentationFileError: ExplainedError, Equatable {
    /// The deck names a layout (by ID) the theme doesn't have.
    case unknownLayout(String)
    /// The deck names a box (by ID) the layout doesn't have.
    case unknownBox(String, layout: String)
    /// A box's font is not installed, so its text can't be written (`StylerError.fontNotFound`).
    case fontNotFound(String)
    /// The written bytes failed the validator (`issues(in:themeFile:)`); no data is returned.
    case invalid([ProPresentationIssue])

    /// The format check's failure lists its issues, one indented line each.
    public func sentence(themeFile: String) -> String {
        let theme = Explanation.themeFile(themeFile)
        return switch self {
        case .unknownLayout(let layout): "\(theme) has no layout \(layout), which the deck uses"
        case .unknownBox(let box, let layout): "\(theme) has no box \(box) in its layout \(layout), which the deck uses"
        case .fontNotFound(let font): StylerError.fontNotFound(font).sentence(themeFile: themeFile)
        case .invalid(let issues):
            "the presentation failed the format check:\n" + issues.map { "  \($0)" }.joined(separator: "\n")
        }
    }
}

// MARK: - Mapping values

extension RVData_UUID {
    init(_ uuid: UUID) {
        self.init(string: uuid.uuidString)   // uppercase, as ProPresenter writes them
    }

    init(string: String) {
        self.init()
        self.string = string
    }
}

private extension RVData_Color {
    init(_ color: RGBAColor) {
        self.init()
        red = Float(color.red)
        green = Float(color.green)
        blue = Float(color.blue)
        alpha = Float(color.alpha)
    }
}
