import SlidesCore
import SwiftUI

/// The list's settings: the one set of controls over the model's settings, on the Paste screen
/// (in a row) and in the inspector (in a form). Their labels are in sentence case (`Verses per
/// slide`), their choices in title case (`As Many as Fit`), like buttons and menu items. They are
/// given without a container, so each place lays them out its own way. Each change is a model action: it replans, and in the workspace it
/// can be undone.
struct ListSettingsControls: View {
    /// Which controls are shown.
    struct Rows: OptionSet {
        let rawValue: Int
        /// `Language 1` and `Language 2`.
        static let translations = Rows(rawValue: 1 << 0)
        /// `Verses per slide`.
        static let mode = Rows(rawValue: 1 << 1)
        /// `Reference`, `Translation name`, `Verse numbers` and `Reference follows the text`.
        static let slideText = Rows(rawValue: 1 << 2)
        /// `Typed in`, the translation the list is typed in, while the two translations number
        /// verses differently. On Paste and by the add field (`ReviewPane`), not in the inspector:
        /// it decides what is typed there.
        static let typedIn = Rows(rawValue: 1 << 3)
    }

    let rows: Rows
    /// The mode picker's label: `Verses per slide` where there is room (Paste), the inspector's
    /// shorter `Splitting`, the entry's own picker's label, so beside it the longest choice
    /// (`As Many as Fit`) fits whole at 360 pt.
    var modeLabel = "Verses per slide"
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let job = model.workspace.job
        if rows.contains(.translations) {
            Picker("Language 1", selection: $model.language1ID) {
                ForEach(model.translationGroups) { group in
                    Section(group.title) {
                        ForEach(group.choices) { Text($0.name).tag($0.id) }
                    }
                }
            }
            Picker("Language 2", selection: $model.language2ID) {
                Text("None").tag(String?.none)
                ForEach(model.translationGroups) { group in
                    Section(group.title) {
                        ForEach(group.choices) { Text($0.name).tag(Optional($0.id)) }
                    }
                }
            }
        }
        if rows.contains(.typedIn), model.translationsNumberDifferently {
            Picker("Typed in", selection: $model.typedInChoiceID) {
                ForEach(model.translations, id: \.id) { Text($0.name).tag($0.id) }
            }
            .help("The translation whose book names and verse numbers the list is typed in; changing it reads the list again")
            .accessibilityHint("Reads the whole list again in this translation's numbering")
        }
        if rows.contains(.mode) {
            Picker(modeLabel, selection: Binding(get: { job.mode }, set: model.setMode)) {
                ForEach(SplitMode.choices, id: \.self) { Text($0.title).tag($0) }
            }
        }
        if rows.contains(.slideText) {
            Picker("Reference", selection: Binding(get: { job.referenceMode }, set: model.setReferenceMode)) {
                Text("This Slide's Verses").tag(ReferenceMode.slide)
                Text("Whole Passage").tag(ReferenceMode.passage)
                Text("Last Slide Only").tag(ReferenceMode.last)
                Text("None").tag(ReferenceMode.none)
            }
            Toggle("Translation name",
                   isOn: Binding(get: { job.showTranslationName }, set: model.setShowTranslationName))
                .disabled(job.referenceMode == .none)
                .help("Adds the translation's short name after the reference, as in John 3:16 (KJV)")
            Toggle("Verse numbers", isOn: Binding(get: { job.showVerseNumbers }, set: model.setShowVerseNumbers))
            Toggle("Reference follows the text",
                   isOn: Binding(get: { job.referenceFollowsText }, set: model.setReferenceFollowsText))
        }
    }
}
