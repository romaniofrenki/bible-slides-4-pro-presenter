import SwiftUI

/// The inspector: the list's settings, the same controls as on the Paste screen and more. Each
/// change replans the whole list.
struct InspectorView: View {
    var body: some View {
        Form {
            Section("Translations") {
                ListSettingsControls(rows: .translations)
            }
            Section("Slides") {
                ListSettingsControls(rows: [.mode, .slideText])
            }
        }
        .formStyle(.grouped)
        .screenRegion("inspector")
    }
}
