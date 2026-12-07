import SlidesCore
import SwiftUI

/// The inspector: the list's settings the model has. The translations come with E06-T02. Each
/// change replans the whole list.
struct InspectorView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let job = model.workspace.job
        Form {
            Section("Slides") {
                Picker("Splitting", selection: Binding(get: { job.mode }, set: model.setMode)) {
                    Text("Join While They Fit").tag(SplitMode.joinIfFits)
                    Text("One Verse per Slide").tag(SplitMode.onePerVerse)
                }
                Picker("Reference", selection: Binding(get: { job.referenceMode }, set: model.setReferenceMode)) {
                    Text("This Slide's Verses").tag(ReferenceMode.slide)
                    Text("Whole Passage").tag(ReferenceMode.passage)
                }
                Toggle("Verse numbers", isOn: Binding(get: { job.showVerseNumbers }, set: model.setShowVerseNumbers))
                Toggle("Reference follows the text",
                       isOn: Binding(get: { job.referenceFollowsText }, set: model.setReferenceFollowsText))
            }
        }
        .formStyle(.grouped)
        .screenRegion("inspector")
    }
}
