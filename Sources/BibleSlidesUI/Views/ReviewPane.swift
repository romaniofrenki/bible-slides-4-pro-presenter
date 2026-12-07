import SwiftUI

/// Review (skeleton): each entry as a plain row with its result in words. The real rows, the
/// add field and the builder are E06-T03.
struct ReviewPane: View {
    @Environment(AppModel.self) private var model
    /// After `Read the List` the list has the focus: the arrows move through it at once.
    @FocusState private var listHasFocus: Bool

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            if let empty = model.reviewEmptyText {
                Text(empty)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $model.selection) {
                    ForEach(Array(model.reviewRows.enumerated()), id: \.element.id) { index, row in
                        ReviewRowView(row: row)
                            .screenRegion("review.row.\(index + 1)")
                    }
                }
                .focused($listHasFocus)
                .onAppear { listHasFocus = true }
                .accessibilityLabel("The list")
            }
            Divider()
            // E06-T03: adds the typed reference after the selected entry.
            TextField("Add a reference…", text: .constant(""))
                .textFieldStyle(.roundedBorder)
                .disabled(true)
                .padding(10)
        }
        .screenRegion("review")
    }
}

private struct ReviewRowView: View {
    let row: ReviewRow

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            StatusMark(status: row.status)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.text)
                if row.needsAttention, let result = row.result {
                    Text(result)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if !row.needsAttention, let result = row.result {
                Text(result)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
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
                .accessibilityLabel("Read")
        case .needsAttention:
            WarningMark()
        case .notPlanned:
            Color.clear
                .frame(width: WarningMark.width, height: 1)
        }
    }
}
