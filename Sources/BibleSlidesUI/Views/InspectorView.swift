import SwiftUI

/// The right column (E13), on `pane`: in the workspace the selected slide large on top
/// (`ColumnPreviewPart`), then `Inspector`: the list's settings, the same controls as on the Paste
/// screen and more, and the selected entry's own, in compact rows. On Paste only the Inspector
/// part shows. A change to the list's settings replans the whole list.
struct InspectorView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            if model.screen == .workspace {
                ColumnPreviewPart()
                PaneRule()
            }
            // Fixed over the rows, which scroll under it. (A scroll view at the column's top, as
            // on Paste, got an extra top inset of about the toolbar's height.)
            PaneHeading(title: "Inspector", trailing: nil)
            ScrollView {
                InspectorRows()
                    .padding(16)
            }
        }
        .background(Look.pane)
        .screenRegion("inspector")
    }
}

/// The settings in groups, a rule between them: the selected entry's under its title (first: it is
/// the entry of the slide above, and so stays in view at the default window), then the list's
/// translations, its slides and its theme, in the mockup's order.
private struct InspectorRows: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The selected entry's own settings (SPL-7); none while no entry is selected.
            if let entry = model.selectedEntrySettings {
                Text(entry.title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityAddTraits(.isHeader)
                InspectorRow("Splitting") {
                    EntryModePicker(model: model, entry: entry.id, title: "Splitting")
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                }
                .screenRegion("inspector.entry")
                if let group = entry.group {
                    InspectorRow("Color") { ColorWell(group: group).fixedSize() }
                        .screenRegion("inspector.entry.color")
                }
                InspectorRow(nil) {
                    Button("Clear Breaks") { model.clearBreaks(entry: entry.id) }
                        .disabled(!model.canClearBreaks(entry: entry.id))
                }
                .screenRegion("inspector.entry.breaks")
                GroupRule()
            }
            ListSettingsControls(rows: .translations, inRows: true)
            // The sources the pickers offer, and how to add or remove one (SRC-4, SRC-5).
            InspectorRow(nil) {
                Button("Translations…") { model.openTranslationsSheet() }
                    .help("See the translations the app can use, import one or remove one (⌥⌘L)")
                    .disabled(!model.canOpenTranslationsSheet)
                    .screenRegion("inspector.translations")
            }
            GroupRule()
            ListSettingsControls(rows: [.mode, .slideText], inRows: true)
            GroupRule()
            // The theme's name and the presets in use; the sheet changes them (TH-3).
            Group {
                InspectorRow("Theme") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(model.themeName)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 0)
                        Button("Theme…") { model.openThemeSheet() }
                            .help("Choose the theme file and its boxes (⇧⌘T)")
                            .disabled(!model.canOpenThemeSheet)
                    }
                }
                InspectorRow(nil) {
                    Text(model.presetsInUseText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .screenRegion("inspector.theme")
        }
    }
}

/// One compact row of the inspector: its label in a 112 pt column (callout, secondary; hidden
/// from VoiceOver, which reads the control's own label), its control in the rest, a pop-up as
/// wide as the column. Without a label, the control alone in the control column: a checkbox with
/// its title, a button.
struct InspectorRow<Control: View>: View {
    static var labelWidth: CGFloat { 112 }

    let title: String?
    let control: Control

    init(_ title: String?, @ViewBuilder control: () -> Control) {
        self.title = title
        self.control = control()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title ?? "")
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: Self.labelWidth, alignment: .leading)
                .accessibilityHidden(true)
            control
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Between the inspector's groups: a rule with room around it.
private struct GroupRule: View {
    var body: some View {
        PaneRule()
            .padding(.vertical, 4)
    }
}
