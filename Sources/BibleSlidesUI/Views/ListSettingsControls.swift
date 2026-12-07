import SlidesCore
import SwiftUI

/// The list's settings: the one set of controls over the model's settings, on the Paste screen
/// (in a row) and in the inspector (in a form). They are given without a container, so each place
/// lays them out its own way. Each change is a model action: it replans, and in the workspace it
/// can be undone.
struct ListSettingsControls: View {
    /// Which controls are shown.
    struct Rows: OptionSet {
        let rawValue: Int
        /// `Language 1`, `Language 2` and, when the two number verses differently, `List typed in`.
        static let translations = Rows(rawValue: 1 << 0)
        /// `Splitting`.
        static let mode = Rows(rawValue: 1 << 1)
        /// `Reference`, `Verse numbers` and `Reference follows the text`.
        static let slideText = Rows(rawValue: 1 << 2)
    }

    let rows: Rows
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let job = model.workspace.job
        if rows.contains(.translations) {
            Picker("Language 1", selection: $model.language1ID) {
                ForEach(model.translationChoices, id: \.id) { Text($0.name).tag($0.id) }
            }
            // The choices load with the first plan, an instant after the window opens.
            .disabled(model.translationChoices.isEmpty)
            Picker("Language 2", selection: $model.language2ID) {
                Text("None").tag(String?.none)
                Divider()
                ForEach(model.translationChoices, id: \.id) { Text($0.name).tag(Optional($0.id)) }
            }
            .disabled(model.translationChoices.isEmpty)
            if model.translationsNumberDifferently {
                Picker("List typed in", selection: $model.typedInChoiceID) {
                    ForEach(model.translations, id: \.id) { Text($0.name).tag($0.id) }
                }
                .help("The translation whose verse numbers the list uses")
            }
        }
        if rows.contains(.mode) {
            Picker("Splitting", selection: Binding(get: { job.mode }, set: model.setMode)) {
                Text("Join While They Fit").tag(SplitMode.joinIfFits)
                Text("One Verse per Slide").tag(SplitMode.onePerVerse)
            }
        }
        if rows.contains(.slideText) {
            Picker("Reference", selection: Binding(get: { job.referenceMode }, set: model.setReferenceMode)) {
                Text("This Slide's Verses").tag(ReferenceMode.slide)
                Text("Whole Passage").tag(ReferenceMode.passage)
            }
            Toggle("Verse numbers", isOn: Binding(get: { job.showVerseNumbers }, set: model.setShowVerseNumbers))
            Toggle("Reference follows the text",
                   isOn: Binding(get: { job.referenceFollowsText }, set: model.setReferenceFollowsText))
        }
    }
}
