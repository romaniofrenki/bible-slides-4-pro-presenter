import SlidesCore
import SwiftUI

/// The choices of one entry's splitting mode (SPL-7): `List Default`, then the modes. The same
/// picker is in the inspector's section, the row's context menu and the `Entry` menu
/// (`title` is its label). Off while the entry is none or a sheet is open.
struct EntryModePicker: View {
    let model: AppModel
    let entry: ListEntry.ID?
    let title: String

    var body: some View {
        Picker(title, selection: Binding(get: { entry.flatMap(model.ownMode) },
                                         set: { mode in if let entry { model.setMode(mode, for: entry) } })) {
            Text("List Default").tag(SplitMode?.none)
            Divider()
            ForEach(SplitMode.choices, id: \.self) { Text($0.title).tag(Optional($0)) }
        }
        .disabled(!model.canSetMode(entry: entry))
    }
}
