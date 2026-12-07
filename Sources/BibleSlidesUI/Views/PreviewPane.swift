import SlidesCore
import SwiftUI

/// Preview (skeleton): each group's name, count and slide labels as text; the drawn slides are
/// E06-T05. When nothing can be planned, a bar across the top says why.
struct PreviewPane: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            if let problem = model.problem {
                if let themeProblem = model.themeProblem {
                    ProblemBar(sentence: problem, file: themeProblem.shownPath) { model.chooseThemeFile($0) }
                        .padding(12)
                        .screenRegion("problem")
                } else {
                    ProblemBar(sentence: problem)
                        .padding(12)
                        .screenRegion("problem")
                }
            }
            if let empty = model.previewEmptyText {
                Text(empty)
                    .foregroundStyle(.secondary)
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        ForEach(model.previewGroups) { group in
                            GroupSection(group: group)
                        }
                    }
                    .padding(20)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .screenRegion("preview")
    }
}

private struct GroupSection: View {
    let group: PreviewGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let color = group.color {
                    Circle()
                        .fill(Color(.sRGB, red: color.red, green: color.green, blue: color.blue, opacity: color.alpha))
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)
                }
                Text(group.name)
                    .font(.headline)
                Text(group.slideCount)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .leading)],
                      alignment: .leading, spacing: 6) {
                ForEach(Array(group.labels.enumerated()), id: \.offset) { _, label in
                    Text(label)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}
