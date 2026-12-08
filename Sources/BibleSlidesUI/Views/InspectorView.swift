import SwiftUI

/// The inspector: the list's settings, the same controls as on the Paste screen and more. Each
/// change replans the whole list.
struct InspectorView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            // The theme's name and the preset in use; the sheet changes them (TH-3).
            Section("Theme") {
                LabeledContent {
                    Button("Theme…") { model.openThemeSheet() }
                        .help("Choose the theme file and its boxes (⇧⌘T)")
                        .disabled(!model.canOpenThemeSheet)
                } label: {
                    Text(model.themeName)
                    Text(model.presetsInUseText)
                }
                .screenRegion("inspector.theme")
            }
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
