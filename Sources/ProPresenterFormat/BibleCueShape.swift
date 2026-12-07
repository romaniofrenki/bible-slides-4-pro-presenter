import ProPresenterSchema

/// The shape of a cue ProPresenter's Bible panel makes: the field paths of the cue around the
/// slide (cue, action, label, slide wrapper), with the slide's contents left out. Taken from
/// ProPresenter 21.2's own Bible-panel cues in the user's presentation (spike S1; paths only,
/// no values). `ValidatorTests.referenceShapeMatchesProPresentersOwnCue` checks it against
/// that file where it exists.
enum BibleCueShape {
    /// Every Bible-panel cue sets exactly these.
    static let required: Set<String> = [
        "uuid", "uuid.string",
        "completion_action_type",
        "hot_key",
        "isEnabled",
        "actions", "actions.uuid", "actions.uuid.string",
        "actions.label",
        "actions.isEnabled",
        "actions.type",
        "actions.slide", "actions.slide.presentation",
        "actions.slide.presentation.base_slide",
        "actions.slide.presentation.chord_chart", "actions.slide.presentation.chord_chart.platform",
    ]

    /// Allowed but not needed:
    /// - the label's text: every Bible-panel cue has one, but proto3 writes no empty string,
    ///   so a slide with an empty label has none;
    /// - a label color: ProPresenter lets the user color a slide's label; the Bible panel and
    ///   the writer set none. A channel at 0 is not written, so each channel is optional on its own.
    static let optional: Set<String> = [
        "actions.label.text",
        "actions.label.color",
        "actions.label.color.red", "actions.label.color.green",
        "actions.label.color.blue", "actions.label.color.alpha",
    ]

    struct Differences: Equatable {
        var missing: [String]
        var extra: [String]
    }

    /// The required paths `cue` lacks and the paths it sets beyond the shape, sorted.
    /// The slide's contents and fields the schema doesn't know are not part of the shape.
    static func differences(of cue: RVData_Cue) -> Differences {
        let slide = "actions.slide.presentation.base_slide."
        let paths = FieldPaths.of(cue).filter { !$0.hasPrefix(slide) && !FieldPaths.isUnknown($0) }
        return Differences(
            missing: required.subtracting(paths).sorted(),
            extra: paths.subtracting(required).subtracting(optional).sorted()
        )
    }
}
