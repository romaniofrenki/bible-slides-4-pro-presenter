import AppKit

/// The screenshot walk's windows, kept out of sight so it can run on a Mac in use: each is fully
/// transparent and lets clicks through to what is under it. The walk's pictures are drawn by the
/// views themselves (`cacheDisplay`), which never see the window's alpha.
///
/// The window stays where the walk puts it, on the sharpest screen: moved beyond every screen it
/// would be pulled back onto one by each sheet it begins (AppKit keeps a sheet on a screen,
/// whatever `constrainFrameRect(_:to:)` says), and its scale would depend on no screen.
@MainActor
enum OutOfSight {
    static func hide(_ window: NSWindow) {
        window.alphaValue = 0
        window.ignoresMouseEvents = true
    }

    /// From now on, each sheet or question any window begins is hidden before it shows: it is a
    /// window of its own, made when it is begun. The observer is the caller's to keep.
    static func hideEverySheet() -> NSObjectProtocol {
        NotificationCenter.default.addObserver(forName: NSWindow.willBeginSheetNotification, object: nil,
                                               queue: nil) { _ in
            // Posted before the sheet is attached, on the main thread: the sheet is already among
            // the app's windows, not yet shown.
            MainActor.assumeIsolated { NSApp.windows.forEach(hide) }
        }
    }
}
