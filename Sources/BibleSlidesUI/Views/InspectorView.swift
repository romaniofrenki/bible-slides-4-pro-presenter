import SwiftUI

/// The inspector: the list's settings, the same controls as on the Paste screen and more, and the
/// selected entry's own. A change to the list's replans the whole list.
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
                // The sources the pickers offer, and how to add or remove one (SRC-4, SRC-5).
                Button("Translations…") { model.openTranslationsSheet() }
                    .help("See the translations the app can use, import one or remove one (⌥⌘L)")
                    .disabled(!model.canOpenTranslationsSheet)
                    .screenRegion("inspector.translations")
            }
            Section("Slides") {
                ListSettingsControls(rows: [.mode, .slideText], modeLabel: "Splitting")
            }
            // The selected entry's own settings (SPL-7); none while no entry is selected.
            if let entry = model.selectedEntrySettings {
                Section(entry.title) {
                    EntryModePicker(model: model, entry: entry.id, title: "Splitting")
                        .screenRegion("inspector.entry")
                    if let group = entry.group {
                        LabeledContent("Color") { ColorWell(group: group) }
                            .screenRegion("inspector.entry.color")
                    }
                    Button("Clear Breaks") { model.clearBreaks(entry: entry.id) }
                        .disabled(!model.canClearBreaks(entry: entry.id))
                        .screenRegion("inspector.entry.breaks")
                }
            }
        }
        .formStyle(.grouped)
        // The pane's own surface shows through the form.
        .scrollContentBackground(.hidden)
        .background(Look.pane)
        .screenRegion("inspector")
    }
}
