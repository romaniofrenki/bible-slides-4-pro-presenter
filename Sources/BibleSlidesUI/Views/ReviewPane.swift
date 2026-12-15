import SlidesCore
import SwiftUI

/// Review (IN-6): each entry of the list as it was read, and at the foot of the list the field
/// that adds a reference after the selected entry (⌘L).
///
/// The list's plain keys act only while it has the focus (`AppModel.handleListKey`): a digit
/// chooses a candidate on the selected row, ⌫ removes the entry, ↩ edits it in place; every other
/// character is taken, so the list never selects a row by typing. ↑ and ↓ are the list's own:
/// they move the selection, and the preview follows it. The model's `reviewFocus` and the
/// window's focus are kept in step here.
struct ReviewPane: View {
    @Environment(AppModel.self) private var model
    @FocusState private var listHasFocus: Bool

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            ReviewHeading()
            if let empty = model.reviewEmptyText {
                Text(empty)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { scroller in
                    List(selection: $model.selection) {
                        ForEach(Array(model.reviewRows.enumerated()), id: \.element.id) { index, row in
                            ReviewRowView(row: row, marks: model.preview.markCounts(for: row.id))
                                .screenRegion("review.row.\(index + 1)")
                                // An issue row is tinted amber; the selection stays the system's.
                                .listRowBackground(row.needsAttention ? IssueRowBackground() : nil)
                                // A library column: the rows stand apart by their space alone.
                                .listRowSeparator(.hidden)
                        }
                        // The system's drag to reorder, and VoiceOver's reorder actions (IN-8).
                        .onMove { model.move(entries: $0, to: $1) }
                    }
                    // The pane's own surface shows through the list.
                    .scrollContentBackground(.hidden)
                    .focused($listHasFocus)
                    // The list's own double-click and context menu: the rows add no gesture, so a
                    // click selects and gives the list the keys, a double-click anywhere on a row
                    // edits it (a candidate's button takes its own clicks), and a drag still moves.
                    .contextMenu(forSelectionType: ListEntry.ID.self) { entries in
                        if let entry = entries.first { EntryContextMenu(entry: entry, model: model) }
                    } primaryAction: { entries in
                        if let entry = entries.first { model.requestEditing(entry) }
                    }
                    // ⌫ and the system's Edit ▸ Delete, only while the list has the focus.
                    .onDeleteCommand { _ = model.handleListKey(.delete) }
                    .onKeyPress(phases: .down) { press in
                        // Shortcuts with ⌘, ⌃ or ⌥ are the menus'.
                        guard press.modifiers.isDisjoint(with: [.command, .control, .option]),
                              let key = press.characters.first.flatMap(ListKey.init) else { return .ignored }
                        return model.handleListKey(key) ? .handled : .ignored
                    }
                    // `Next Issue` and a removal move the selection: the list shows it.
                    .onChange(of: model.selection) {
                        if let selection = model.selection { scroller.scrollTo(selection) }
                    }
                    .accessibilityLabel("List of references")
                }
            }
            PaneRule()
            // The capsule field and its `Add` button: a click is ↩ in the field (`addFromField`).
            // Under them, while the translations number verses differently, `Typed in`: it decides
            // what is typed in the field, on a line of its own because the column has no room for
            // it beside the field and `Add`.
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    AddField()
                    AddButton()
                }
                if model.translationsNumberDifferently {
                    ListSettingsControls(rows: .typedIn)
                        .fixedSize()
                        .screenRegion("review.add.typedIn")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .screenRegion("review.add")
        }
        .onAppear { model.reviewAppeared() }
        .onChange(of: listHasFocus) { model.reviewFocusChanged(.list, isFocused: listHasFocus) }
        // Each change of the list made here is said to VoiceOver.
        .onChange(of: model.reviewAnnouncementCount) {
            if let sentence = model.reviewAnnouncement { AccessibilityNotification.Announcement(sentence).post() }
        }
        // The model moves the focus to the list (an edit read or given up); the fields take it
        // themselves.
        .onChange(of: model.reviewFocus, initial: true) {
            if model.reviewFocus == .list { listHasFocus = true }
        }
        .background(Look.pane)
        .screenRegion("review")
    }
}

/// The column's heading: `Review` and, at its trailing edge, the count (`5 references`), over a
/// rule.
private struct ReviewHeading: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Review")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if let count = model.reviewCountText {
                    Text(count)
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 36)
            PaneRule()
        }
    }
}

/// A line between parts of the pane.
private struct PaneRule: View {
    var body: some View {
        Look.rule.frame(height: 1)
    }
}

/// The add field as a capsule: a `+`, then the system's field without its own bezel, prompt
/// `Add a reference`. Its edge takes the accent color while it has the caret, as a focus ring.
private struct AddField: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let focused = model.reviewFocus == .addField
        HStack(spacing: 6) {
            Image(systemName: "plus")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            EntryTextField(text: $model.addText, placeholder: "Add a reference", label: "Add a reference",
                           isFocused: focused, isBordered: false,
                           onFocus: { model.reviewFocusChanged(.addField, isFocused: true) },
                           onKey: { model.handleEntryKey($0) },
                           onBlur: { model.reviewFocusChanged(.addField, isFocused: false) })
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(height: 30)
        // Ground and edge in one shape under the field: nothing is drawn over the system's view.
        .background(
            Capsule()
                .fill(Look.ground)
                .strokeBorder(focused ? AnyShapeStyle(.tint) : AnyShapeStyle(Look.rule), lineWidth: focused ? 2 : 1)
        )
        .help("Add references after the selected entry (⌘L)")
    }
}

/// `Add`, at the trailing end of the add field: the default button while the field has text, off
/// and plain while it is blank or a sheet is open. It does what ↩ in the field does.
private struct AddButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button("Add") { model.addFromField() }
            .buttonStyle(.bordered)
            // Rounded as the field beside it, and as tall.
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(!model.canCommitAdd)
            .help("Add the references after the selected entry (↩)")
            .accessibilityHint("Adds the references in the field")
            .screenRegion("review.add.button")
    }
}
