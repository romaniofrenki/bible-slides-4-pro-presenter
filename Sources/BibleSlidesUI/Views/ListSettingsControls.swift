import SlidesCore
import SwiftUI

/// The list's settings: the one set of controls over the model's settings, on the Paste screen
/// (in a row) and in the inspector (in its compact rows, `inRows`). Their labels are in sentence
/// case (`Verses per slide`), their choices in title case (`As Many as Fit`), like buttons and
/// menu items. They are given without a container, so each place lays them out its own way. Each
/// change is a model action: it replans, and in the workspace it can be undone.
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
    /// Each control in an `InspectorRow`: a pop-up's label in the row's label column, a checkbox in
    /// its control column with its own title.
    var inRows = false
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let job = model.workspace.job
        if rows.contains(.translations) {
            popUp("Language 1") { title in
                Picker(title, selection: $model.language1ID) {
                    ForEach(model.translationGroups) { group in
                        Section(group.title) {
                            ForEach(group.choices) { Text($0.name).tag($0.id) }
                        }
                    }
                }
            }
            popUp("Language 2") { title in
                Picker(title, selection: $model.language2ID) {
                    Text("None").tag(String?.none)
                    ForEach(model.translationGroups) { group in
                        Section(group.title) {
                            ForEach(group.choices) { Text($0.name).tag(Optional($0.id)) }
                        }
                    }
                }
            }
        }
        if rows.contains(.typedIn), model.translationsNumberDifferently {
            popUp("Typed in") { title in
                Picker(title, selection: $model.typedInChoiceID) {
                    ForEach(model.translations, id: \.id) { Text($0.name).tag($0.id) }
                }
                .help("The translation whose book names and verse numbers the list is typed in; changing it reads the list again")
                .accessibilityHint("Reads the whole list again in this translation's numbering")
            }
        }
        if rows.contains(.mode) {
            popUp("Verses per slide") { title in
                Picker(title, selection: Binding(get: { job.mode }, set: model.setMode)) {
                    ForEach(SplitMode.choices, id: \.self) { Text($0.title).tag($0) }
                }
            }
        }
        if rows.contains(.slideText) {
            popUp("Reference") { title in
                Picker(title, selection: Binding(get: { job.referenceMode }, set: model.setReferenceMode)) {
                    Text("This Slide's Verses").tag(ReferenceMode.slide)
                    Text("Whole Passage").tag(ReferenceMode.passage)
                    Text("Last Slide Only").tag(ReferenceMode.last)
                    Text("None").tag(ReferenceMode.none)
                }
            }
            checkbox(Toggle("Translation name",
                            isOn: Binding(get: { job.showTranslationName }, set: model.setShowTranslationName))
                .disabled(job.referenceMode == .none)
                .help("Adds the translation's short name after the reference, as in John 3:16 (KJV)"))
            checkbox(Toggle("Verse numbers", isOn: Binding(get: { job.showVerseNumbers }, set: model.setShowVerseNumbers)))
            checkbox(Toggle("Reference follows the text",
                            isOn: Binding(get: { job.referenceFollowsText }, set: model.setReferenceFollowsText)))
        }
    }

    /// A pop-up titled `title`: in the inspector's rows (`inRows`) its label in the row's label
    /// column and the pop-up as wide as the rest; elsewhere the pop-up with its own label.
    @ViewBuilder private func popUp(_ title: String, @ViewBuilder _ picker: (String) -> some View) -> some View {
        if inRows {
            InspectorRow(title) { picker(title).labelsHidden().frame(maxWidth: .infinity) }
        } else {
            picker(title)
        }
    }

    /// A checkbox: in the inspector's rows in the control column, with its own title.
    @ViewBuilder private func checkbox(_ toggle: some View) -> some View {
        if inRows {
            InspectorRow(nil) { toggle }
        } else {
            toggle
        }
    }
}
