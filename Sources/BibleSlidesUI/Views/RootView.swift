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
        // With the right column at its narrowest, 360, the window's smallest width: there the
        // Inspector's longest row (`Language 1` and a translation's full name) fits.
        .frame(minWidth: 640)
        .navigationTitle("Bible Slides")
        // The right column: the selected slide over the Inspector, open at launch.
        .inspector(isPresented: $model.inspectorIsOpen) {
            InspectorView()
                .inspectorColumnWidth(min: 360, ideal: 376, max: 420)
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
