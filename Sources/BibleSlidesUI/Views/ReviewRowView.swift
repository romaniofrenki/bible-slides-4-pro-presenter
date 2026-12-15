import SlidesCore
import SwiftUI

/// One row of the Review list, as a library column's: the group's color square (the warning mark
/// for an entry that needs attention, nothing while nothing is planned), the reference as typed in
/// semibold with its slides' marks, and at the trailing edge the slide count or `Issue`; under
/// them how it was read when that isn't the typed text, why the entry needs attention (in amber),
/// its own mode, and an ambiguous book's candidates as numbered buttons. While the entry is
/// edited its typed text is a field. The list gives it its double-click and its context menu
/// (`ReviewPane`): the row adds no gesture, so a click stays the list's.
struct ReviewRowView: View {
    let row: ReviewRow
    /// The marks on the entry's slides, counted as in its group's header.
    let marks: MarkCounts
    @Environment(AppModel.self) private var model

    private var title: some View {
        Text(row.text)
            .fontWeight(.semibold)
            .lineLimit(1)
            .truncationMode(.middle)
            .help(row.text)
    }

    /// The entry's slide marks and its breaks by hand.
    private var marksView: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            MarkCountsView(counts: marks)
            PinCount(count: model.decisionCount(for: row.id))
        }
    }

    /// Under the typed text: how it was read, the entry's own mode, and, with `marksBelow`, the
    /// marks, after the mode or alone.
    @ViewBuilder
    private func details(marksBelow: Bool) -> some View {
        if let reading = row.reading {
            Text(reading)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(reading)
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
            StatusMark(status: row.status, color: row.color)
            VStack(alignment: .leading, spacing: 2) {
                if row.isEditing {
                    EntryTextField(text: $model.editText, placeholder: row.text, label: "Reference",
                                   isFocused: model.reviewFocus == .editing,
                                   onFocus: { model.reviewFocusChanged(.editing, isFocused: true) },
                                   onKey: { model.handleEntryKey($0) },
                                   onBlur: { model.reviewFocusChanged(.editing, isFocused: false) })
                        // In the typed text's place, its text where it was: the bezel's insets
                        // don't move the row.
                        .padding(.vertical, -3)
                        .padding(.leading, -4)
                    details(marksBelow: false)
                } else {
                    // The typed text whole and its marks beside it when they fit on a line; else
                    // the marks go under it, next to the mode line or alone. Only when the text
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
                // What to act on: in the issue color.
                if let message = row.message {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(Look.amber)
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
            if let trailing = row.trailingText {
                Text(trailing)
                    .font(.subheadline)
                    .fontWeight(row.needsAttention ? .semibold : .regular)
                    .foregroundStyle(row.needsAttention ? AnyShapeStyle(Look.amber) : AnyShapeStyle(.tertiary))
                    .monospacedDigit()
                    .fixedSize()
                    // The mark says it already.
                    .accessibilityHidden(row.needsAttention)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 2)
        // One element to read; a row with buttons or a field keeps them reachable.
        .accessibilityElement(children: row.candidates.isEmpty && !row.isEditing ? .combine : .contain)
    }
}

/// An issue row's ground: `amberFill` with an amber edge and 8 corners, inside the list's row
/// insets as the system's selection is.
struct IssueRowBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Look.amberFill)
            .strokeBorder(Look.amberEdge)
            .padding(.horizontal, 8)
            // Two issue rows in a row stand apart.
            .padding(.vertical, 2)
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

/// The row's mark, in an 18 pt column so the texts stay aligned: the group's color as a 12 pt
/// rounded square when it was read (VoiceOver: `Was read`), the warning mark when it needs
/// attention, a blank while nothing is planned.
private struct StatusMark: View {
    let status: ReviewRow.Status
    let color: RGBAColor?

    var body: some View {
        switch status {
        case .read:
            RoundedRectangle(cornerRadius: 3)
                .fill(color.map { Color(rgba: $0) } ?? .clear)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.black.opacity(0.25)))
                .frame(width: 12, height: 12)
                // Centred on the first line's capitals: its baseline 1 pt above its foot.
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                .frame(width: WarningMark.width)
                .accessibilityElement()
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
