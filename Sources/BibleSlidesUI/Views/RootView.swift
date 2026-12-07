import SwiftUI

/// The window's content: Paste or the workspace, the toolbar over both, and the inspector.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        @Bindable var model = model
        Group {
            switch model.screen {
            case .paste: PasteView()
            case .workspace: WorkspaceView()
            }
        }
        // With the inspector's 360, the window's smallest width: there the inspector's longest row
        // (`List numbered as` and a translation's full name) fits.
        .frame(minWidth: 640)
        .navigationTitle("Bible Slides")
        .inspector(isPresented: $model.inspectorIsOpen) {
            InspectorView()
                .inspectorColumnWidth(min: 360, ideal: 360, max: 420)
        }
        // Over the inspector too, so the trailing items sit at the window's trailing edge.
        .toolbar { WindowToolbar() }
        .confirmationDialog("Start a new list?",
                            isPresented: Binding(get: { model.pendingNewList }, set: { if !$0 { model.cancelNewList() } })) {
            Button("New List", role: .destructive) { model.confirmNewList() }
            Button("Cancel", role: .cancel) { model.cancelNewList() }
        } message: {
            Text("The current list will be cleared.")
        }
        .sheet(isPresented: Binding(get: { model.exportSheet != nil }, set: { if !$0 { model.closeExport() } })) {
            if let sheet = model.exportSheet { ExportSheetView(sheet: sheet) }
        }
        // The model's steps go to the window's undo manager, so the system's Undo reaches them.
        .onAppear { model.undoManager = undoManager }
        .onChange(of: undoManager) { model.undoManager = undoManager }
        // The window's smallest size, the inspector open or not, is 1000 × 700; the content's
        // height is that less the toolbar's 52.
        .frame(minWidth: 1000, minHeight: 648)
    }
}

/// `New List`, `Add` at the leading edge; the attention count and `Next Issue` in the middle when
/// an entry needs attention; `Inspector` and `Export…` at the trailing edge. The menus hold the
/// same actions with their shortcuts. Every button shows its name, not only an icon.
private struct WindowToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button("New List", systemImage: "square.and.pencil") { model.requestNewList() }
                .labelStyle(.titleAndIcon)
                .help("Start a new list (⌘N)")
                .disabled(!model.canStartNewList)
            // E06-T03: the add field and the builder.
            Button("Add", systemImage: "plus") {}
                .labelStyle(.titleAndIcon)
                .help("Add a reference (⌘L)")
                .disabled(true)
        }
        ToolbarItem(placement: .principal) {
            if let attention = model.attentionText {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    WarningMark()
                    Text(attention)
                    // E06-T03: walking through the entries that need attention.
                    Button("Next Issue", systemImage: "arrow.down.circle") {}
                        .labelStyle(.titleAndIcon)
                        .help("Go to the next entry that needs attention (⌘')")
                        .disabled(true)
                        .padding(.leading, 4)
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
                .labelStyle(.titleAndIcon)
                .help("Show or hide the list's settings (⌥⌘I)")
            Button("Export…", systemImage: "square.and.arrow.up") { model.openExport() }
                .labelStyle(.titleAndIcon)
                .help("Export the presentation (⌘E)")
                .disabled(!model.canOpenExport)
        }
    }
}
