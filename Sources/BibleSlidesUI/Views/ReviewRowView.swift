import SlidesCore
import SwiftUI

/// One row of the Review list: the status mark, the reference as read and its slides' marks, the
/// slide count and the group's color at the trailing edge; under them the typed text when it
/// wasn't read as typed, why the entry needs attention, and an ambiguous book's candidates as
/// numbered buttons. While the entry is edited its title is a field.
struct ReviewRowView: View {
    let row: ReviewRow
    /// The marks on the entry's slides, counted as in its group's header.
    let marks: MarkCounts
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        // A double-click edits the row in place, as ↩ does: on every part but the candidates' buttons
        // (a double-click there only chooses). A simultaneous gesture keeps the list's own click,
        // which selects the row.
        let editsInPlace = TapGesture(count: 2).onEnded { model.beginEditing(row.id) }
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            StatusMark(status: row.status)
                .contentShape(Rectangle())
                .simultaneousGesture(editsInPlace)
            VStack(alignment: .leading, spacing: 2) {
              VStack(alignment: .leading, spacing: 2) {
                if row.isEditing {
                    EntryTextField(text: $model.editText, placeholder: row.text, label: "Reference",
                                   isFocused: model.reviewFocus == .editing,
                                   onFocus: { model.reviewFocusChanged(.editing, isFocused: true) },
                                   onKey: { model.handleEntryKey($0) },
                                   onBlur: { model.reviewFocusChanged(.editing, isFocused: false) })
                        // In the title's place, its text where the title's was: the bezel's
                        // insets don't move the row.
                        .padding(.vertical, -3)
                        .padding(.leading, -4)
                } else {
                    // The marks follow the reference; the slide count stands alone at the trailing edge.
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(row.title)
                        MarkCountsView(counts: marks)
                        PinCount(count: model.decisionCount(for: row.id))
                    }
                }
                if let typed = row.typedText {
                    Text(typed)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                if let mode = row.modeText {
                    Text(mode)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                // What to act on: primary.
                if let message = row.message {
                    Text(message)
                        .font(.callout)
                }
              }
              .contentShape(Rectangle())
              .simultaneousGesture(editsInPlace)
                if !row.candidates.isEmpty {
                    FlowLayout(spacing: 6, rowSpacing: 6) {
                        ForEach(row.candidates, id: \.number) { candidate in
                            CandidateButton(candidate: candidate) { model.chooseCandidate(candidate.number, for: row.id) }
                        }
                    }
                    .padding(.top, 4)
                }
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let count = row.slideCount {
                    Text(count)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .fixedSize()
                }
                if let color = row.color {
                    // The group's color, as its thumbnails' bar shows it; the preview's well names it.
                    Circle()
                        .fill(Color(rgba: color))
                        .overlay(Circle().strokeBorder(.separator))
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
            .simultaneousGesture(editsInPlace)
        }
        .padding(.vertical, 2)
        // The same items as the `Entry` menu, on this row whichever is selected.
        .contextMenu {
            Button("Edit Reference") { model.beginEditing(row.id) }
                .disabled(!model.canBeginEditing(row.id))
            Button("Delete") { model.removeEntry(row.id) }
                .disabled(!model.canRemoveEntry(row.id))
            Divider()
            EntryModePicker(model: model, entry: row.id, title: "Splitting")
            Divider()
            Button("Clear Breaks") { model.clearBreaks(entry: row.id) }
                .disabled(!model.canClearBreaks(entry: row.id))
        }
        // One element to read; a row with buttons or a field keeps them reachable.
        .accessibilityElement(children: row.candidates.isEmpty && !row.isEditing ? .combine : .contain)
    }
}

/// A candidate of an ambiguous book: its digit and its name. The digit chooses it on the
/// selected row; a click does too.
private struct CandidateButton: View {
    let candidate: ReviewRow.Candidate
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 4) {
                if let symbol = candidate.keySymbol {
                    Image(systemName: symbol)
                        .accessibilityHidden(true)
                }
                Text(candidate.name)
            }
        }
        .controlSize(.small)
        .help(candidate.help)
        .accessibilityLabel(candidate.label)
        .accessibilityHint(candidate.hint ?? "")
    }
}

/// The row's mark: a check when it was read as meant, a warning when it needs attention, a
/// blank of the same width while nothing is planned, so the texts stay aligned.
private struct StatusMark: View {
    let status: ReviewRow.Status

    var body: some View {
        switch status {
        case .read:
            Image(systemName: "checkmark.circle")
                .foregroundStyle(.secondary)
                .frame(width: WarningMark.width)
                .accessibilityLabel(status.spokenLabel ?? "")
        case .needsAttention:
            WarningMark()
        case .notPlanned:
            Color.clear
                .frame(width: WarningMark.width, height: 1)
        }
    }
}
