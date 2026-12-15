import SwiftUI

/// The window's toolbar in the new look's capsule groups (E13): `New List | Add Reference` and
/// `Undo | Redo` at the leading edge, the amber issue capsule `1 issue | Next Issue` in the middle
/// while there is an issue, `Inspector` and the prominent `Export…` at the trailing edge. The
/// groups are the system's: each `ToolbarItemGroup` shares one capsule, a fixed `ToolbarSpacer`
/// parts two groups. The menus hold the same actions with their shortcuts. Every button shows its
/// name, not only an icon.
struct WindowToolbar: ToolbarContent {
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
        }
        groupGap(placement: .navigation)
        ToolbarItemGroup(placement: .navigation) {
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
            if let count = model.issueText {
                IssueCapsule(count: count)
            }
        }
        .withoutSharedBackground()
        flexibleSpace
        ToolbarItem(placement: .automatic) {
            // A toggle, so the toolbar shows it on while the column is open.
            @Bindable var model = model
            Toggle(isOn: $model.inspectorIsOpen) {
                Label("Inspector", systemImage: "sidebar.trailing")
            }
            .toggleStyle(.button)
            .labelStyle(.titleAndIcon)
            .help("Show or hide the list's settings (⌥⌘I)")
        }
        groupGap(placement: .automatic)
        ToolbarItem(placement: .automatic) {
            // The one prominent capsule, in the accent color.
            Button("Export…", systemImage: "square.and.arrow.up") { model.openExport() }
                .labelStyle(.titleAndIcon)
                .buttonStyle(.borderedProminent)
                .help("Export the presentation (⌘E)")
                .disabled(!model.canOpenExport)
        }
    }

    /// The flexible space before the trailing items: without it they would follow the others
    /// instead of sitting at the trailing edge. The system's flexible spacer from macOS 26, where
    /// an item of our own (a `Spacer`) would get a capsule of its own; the `Spacer` item before.
    @ToolbarContentBuilder
    private var flexibleSpace: some ToolbarContent {
        if #available(macOS 26, *) {
            ToolbarSpacer(.flexible)
        } else {
            ToolbarItem(placement: .automatic) {
                Spacer()
            }
        }
    }

    /// The gap between two capsule groups: the system's fixed spacer where it draws the groups as
    /// capsules (macOS 26 and later); none before, where each button has its own bezel.
    @ToolbarContentBuilder
    private func groupGap(placement: ToolbarItemPlacement) -> some ToolbarContent {
        if #available(macOS 26, *) {
            ToolbarSpacer(.fixed, placement: placement)
        }
    }
}

/// The warning mark and the count, then `Next Issue`, in one amber capsule: `Look.amberFill`
/// with a `Look.amberEdge` edge, the words in `Look.amber`. The count says what the mark does.
private struct IssueCapsule: View {
    @Environment(AppModel.self) private var model
    let count: String

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                WarningMark()
                    .accessibilityHidden(true)
                Text(count)
                    .fontWeight(.semibold)
                    .monospacedDigit()
            }
            // The rule between the two halves, in the capsule's edge color.
            Rectangle()
                .fill(Look.amberEdge)
                .frame(width: 1, height: 16)
            Button("Next Issue", systemImage: "arrow.down") { model.nextIssue() }
                .labelStyle(.titleAndIcon)
                .buttonStyle(.borderless)
                .help("Go to the next issue (⌘')")
                .disabled(!model.canGoToNextIssue)
        }
        .foregroundStyle(Look.amber)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .fixedSize()
        .background(Capsule().fill(Look.amberFill))
        .overlay(Capsule().strokeBorder(Look.amberEdge))
        .screenRegion("toolbar.issues")
        // Apart from the groups beside it when the window is too narrow to center it.
        .padding(.horizontal, 8)
    }
}

private extension ToolbarContent {
    /// Hides the system's shared capsule behind an item that draws its own (macOS 26 and later).
    @ToolbarContentBuilder
    func withoutSharedBackground() -> some ToolbarContent {
        if #available(macOS 26, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}
