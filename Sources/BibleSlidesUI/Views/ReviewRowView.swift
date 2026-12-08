import SlidesCore
import SwiftUI

/// One row of the Review list: the status mark, the reference as read and its slides' marks, the
/// slide count and the group's color at the trailing edge; under them the typed text when it
/// wasn't read as typed, why the entry needs attention, and an ambiguous book's candidates as
/// numbered buttons. While the entry is edited its title is a field. The list gives it its
/// double-click and its context menu (`ReviewPane`): the row adds no gesture, so a click stays the
/// list's.
struct ReviewRowView: View {
    let row: ReviewRow
    /// The marks on the entry's slides, counted as in its group's header.
    let marks: MarkCounts
    @Environment(AppModel.self) private var model

    private var title: some View {
        Text(row.title)
            .lineLimit(1)
            .truncationMode(.middle)
            .help(row.title)
    }

    /// The entry's slide marks and its breaks by hand.
    private var marksView: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            MarkCountsView(counts: marks)
            PinCount(count: model.decisionCount(for: row.id))
        }
    }

    /// Under the title: the typed text when it wasn't read as typed, the entry's own mode, and,
    /// with `marksBelow`, the marks, after the mode or alone.
    @ViewBuilder
    private func details(marksBelow: Bool) -> some View {
        if let typed = row.typedText {
            Text(typed)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        if marksBelow && (!marks.shown.isEmpty || model.decisionCount(for: row.id) > 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let mode = row.modeText {
                    Text(mode)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                marksView
            }
        } else if let mode = row.modeText {
            Text(mode)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    var body: some View {
        @Bindable var model = model
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            StatusMark(status: row.status)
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
                    details(marksBelow: false)
                } else {
                    // The title whole and its marks beside it when they fit on a line; else the
                    // marks go under it, next to the mode line or alone. Only when the title
                    // alone is wider than the column is its middle cut.
                    ViewThatFits(in: .horizontal) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                title
                                marksView
                            }
                            details(marksBelow: false)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            title
                            details(marksBelow: true)
                        }
                    }
                }
                // What to act on: primary.
                if let message = row.message {
                    Text(message)
                        .font(.callout)
                }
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
        }
        .padding(.vertical, 2)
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

/// A row's context menu, the same items as the `Entry` menu, for the row clicked whichever is
/// selected.
struct EntryContextMenu: View {
    let entry: ListEntry.ID
    @Bindable var model: AppModel

    var body: some View {
        Button("Edit Reference") { model.requestEditing(entry) }
            .disabled(!model.canBeginEditing(entry))
        Button("Delete") { model.removeEntry(entry) }
            .disabled(!model.canRemoveEntry(entry))
        Divider()
        EntryModePicker(model: model, entry: entry, title: "Splitting")
        Divider()
        Button("Clear Breaks") { model.clearBreaks(entry: entry) }
            .disabled(!model.canClearBreaks(entry: entry))
    }
}
