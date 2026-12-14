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
        .sheet(isPresented: Binding(get: { model.themeSheet != nil }, set: { if !$0 { model.themeSheet?.requestClose() } })) {
            if let sheet = model.themeSheet { ThemeSheetView(sheet: sheet) }
        }
        .sheet(isPresented: Binding(get: { model.translationsSheet != nil }, set: { if !$0 { model.closeTranslationsSheet() } })) {
            if let sheet = model.translationsSheet { TranslationsSheetView(sheet: sheet) }
        }
        // The model's steps go to the window's undo manager, so the system's Undo reaches them.
        .onAppear { model.undoManager = undoManager }
        .onChange(of: undoManager) { model.undoManager = undoManager }
        // The window's smallest size, the inspector open or not, is 1000 × 700; the content's
        // height is that less the toolbar's 52.
        .frame(minWidth: 1000, minHeight: 648)
    }
}

/// `New List`, `Add Reference`, `Undo`, `Redo` at the leading edge; the issue count and
/// `Next Issue` in the middle while there is an issue; `Inspector` and `Export…` at the trailing
/// edge. The menus hold the same actions with their shortcuts. Every button shows its name, not
/// only an icon.
private struct WindowToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button("New List", systemImage: "square.and.pencil") { model.requestNewList() }
                .labelStyle(.titleAndIcon)
                .help("Start a new list (⌘N)")
                .disabled(!model.canStartNewList)
            Button("Add Reference", systemImage: "plus") { model.focusAddField() }
                .labelStyle(.titleAndIcon)
                .help("Add a reference (⌘L)")
                .disabled(!model.canAddReference)
            // The step Edit ▸ Undo and Redo take, through the window's undo manager.
            Button("Undo", systemImage: "arrow.uturn.backward") { model.undoFromToolbar() }
                .labelStyle(.titleAndIcon)
                .help("Undo the last change (⌘Z)")
                .disabled(!model.canUndoFromToolbar)
            Button("Redo", systemImage: "arrow.uturn.forward") { model.redoFromToolbar() }
                .labelStyle(.titleAndIcon)
                .help("Redo the change (⇧⌘Z)")
                .disabled(!model.canRedoFromToolbar)
        }
        ToolbarItem(placement: .principal) {
            // The warning mark, the count and `Next Issue` together, while there is an issue.
            if let count = model.issueText {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    // The count says it.
                    WarningMark()
                        .accessibilityHidden(true)
                    Text(count)
                    Button("Next Issue", systemImage: "arrow.down.circle") { model.nextIssue() }
                        .labelStyle(.titleAndIcon)
                        .help("Go to the next issue (⌘')")
                        .disabled(!model.canGoToNextIssue)
                        .padding(.leading, 4)
                }
                .fixedSize()
                .screenRegion("toolbar.issues")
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
