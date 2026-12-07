import SwiftUI

/// The window's content: Paste or the workspace, the toolbar over both, and the inspector.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Group {
            switch model.screen {
            case .paste: PasteView()
            case .workspace: WorkspaceView()
            }
        }
        .frame(minWidth: 700)
        .navigationTitle("Bible Slides")
        .inspector(isPresented: $model.inspectorIsOpen) {
            InspectorView()
                .inspectorColumnWidth(min: 280, ideal: 300, max: 400)
        }
        // Over the inspector too, so the trailing items sit at the window's trailing edge.
        // Every toolbar button shows its name, not only an icon with a tooltip.
        .toolbar { WindowToolbar() }
        .labelStyle(.titleAndIcon)
        // The window's smallest size, the inspector open or not, is 1000 × 700; the content's
        // height is that less the toolbar's 52.
        .frame(minWidth: 1000, minHeight: 648)
    }
}

/// `New List`, `Add`; the attention count and `Next Issue` when an entry needs attention;
/// `Inspector` and `Export…` on the right. The menus hold the same actions with their shortcuts.
private struct WindowToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button("New List", systemImage: "square.and.pencil") { model.newList() }
                .help("Start a new list (⌘N)")
            // E06-T03: the add field and the builder.
            Button("Add", systemImage: "plus") {}
                .help("Add a reference (⌘L)")
                .disabled(true)
        }
        ToolbarItem(placement: .principal) {
            if let attention = model.attentionText {
                HStack(spacing: 8) {
                    Text(attention)
                        .foregroundStyle(.secondary)
                    // E06-T03: walking through the entries that need attention.
                    Button("Next Issue", systemImage: "arrow.down.circle") {}
                        .help("Go to the next entry that needs attention (⌘')")
                        .disabled(true)
                }
                .fixedSize()
            }
        }
        // A flexible space: the toolbar gets none of its own, and the trailing items would follow
        // the others instead of sitting at the trailing edge.
        ToolbarItem(placement: .automatic) {
            Spacer()
        }
        ToolbarItemGroup(placement: .automatic) {
            Button("Inspector", systemImage: "sidebar.trailing") { model.inspectorIsOpen.toggle() }
                .help("Show or hide the list's settings (⌥⌘I)")
            // E06-T06: the Export sheet.
            Button("Export…", systemImage: "square.and.arrow.up") {}
                .help("Export the presentation (⌘E)")
                .disabled(true)
        }
    }
}
