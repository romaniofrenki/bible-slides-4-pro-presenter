import AppKit
import Foundation
import SlidesCore

/// `--screenshots <folder>`: walks the app through the states it has and writes a picture of the
/// window in each, drawn by the window itself with its toolbar (no screen recording), with the
/// frames of its named parts next to it; then quits.
///
/// It writes into the folder and into a temporary cache folder (removed at the end), and nowhere
/// else: the settings are remembered in memory only, and the window's frame and state aren't saved.
@MainActor
public final class ScreenshotWalk {
    /// The list pasted on the way: a passage, a psalm, a book that doesn't exist, an ambiguous book.
    static let sampleList = "Ин 3:16-17\nПс 22:1-6\nНечто 1:1\n1. Ин 3:16"
    /// The list in two languages (the Synodal and the KJV): a psalm whose first verses (its title)
    /// the KJV has no counterpart for, and the Synodal's longest verse, cut into parts.
    static let twoLanguageList = "Пс 50:1-3\nНав 21:42"
    /// The window's size in every picture but one: the default one.
    static let windowSize = CGSize(width: 1280, height: 800)
    /// The window's smallest size, for the picture of Paste beside the inspector at it.
    static let smallestWindowSize = CGSize(width: 1000, height: 700)
    /// Pixels per point in every picture, whatever screen the window is on: a Mac may have a 1x
    /// and a 2x screen, and the window may land on either.
    static let scale: CGFloat = 2

    private let model: AppModel
    private let folder: URL
    private let cacheFolder: URL
    let regions = ScreenRegions()

    /// The app's own dependencies, but the settings in memory, the cache and the presets in temporary folders,
    /// and `theme` (only read, through its copy) instead of the default theme when given.
    public static func dependencies(theme: URL?) -> AppModel.Dependencies {
        var dependencies = AppModel.Dependencies.live()
        dependencies.cacheFolder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BibleSlides-screenshots-" + UUID().uuidString, isDirectory: true)
        dependencies.preferences = MemorySettings()
        // Never the app's own presets.
        dependencies.presets = AppModel.Dependencies.temporaryPresets()
        if let theme { dependencies.themeFile = theme }
        return dependencies
    }

    init(model: AppModel, folder: URL, cacheFolder: URL) {
        self.model = model
        self.folder = folder
        self.cacheFolder = cacheFolder
    }

    /// Walks the states, writes the pictures, and quits: 0 when every picture was written.
    func run() async {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let window = try await mainWindow()
            prepare(window)
            try await shoot("01-paste-empty", window)
            model.pasteText = Self.sampleList
            try await shoot("02-paste-text", window)
            // The KJV numbers verses differently from the Synodal: the typed-in choice shows. On
            // Paste a setting is no undo step, so taking it back leaves nothing behind.
            model.language2ID = "kjv"
            try await shoot("02b-paste-two-languages", window)
            // The inspector beside Paste, with the longest row (the typed-in choice), and at the
            // smallest window: there the settings row once sent the layout round in a loop.
            model.inspectorIsOpen = true
            try await shoot("02c-paste-inspector", window)
            try await shoot("02c-paste-inspector-smallest", window, size: Self.smallestWindowSize)
            model.inspectorIsOpen = false
            model.language2ID = nil
            // A word processor's document dropped: refused, the text kept, and the reason shown.
            let document = cacheFolder.appendingPathComponent("Notes.rtf")
            try FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
            try Data("{\\rtf1\\ansi notes}".utf8).write(to: document)
            model.dropFile(document)
            try await shootLightAndDark("07-paste-file-refused", window)
            model.readList()
            model.selection = model.workspace.job.entries.first?.id
            try await shootLightAndDark("03-workspace", window)
            model.inspectorIsOpen = true
            try await shoot("04-workspace-inspector", window)
            model.inspectorIsOpen = false
            let theme = model.themeFile
            model.chooseThemeFile(cacheFolder.appendingPathComponent("Missing theme/Theme"))
            try await shootLightAndDark("05-nothing-planned", window)
            model.newList()
            try await shootLightAndDark("06-paste-no-theme", window)
            try await walkThePreview(window, theme: theme)
            finish(status: 0)
        } catch {
            FileHandle.standardError.write(Data("error: the screenshots stopped: \(error)\n".utf8))
            finish(status: 1)
        }
    }

    /// The preview: one language with a slide selected, the marks (an overflow forced by joining
    /// a psalm's verses), two languages, and a slide shown large.
    private func walkThePreview(_ window: NSWindow, theme: URL) async throws {
        model.chooseThemeFile(theme)
        await model.settled()
        try await read(Self.sampleList)
        let groups = model.preview.groups
        guard groups.count >= 2, let second = groups[1].slides.dropFirst().first ?? groups[1].slides.first else {
            throw Failure(description: "the sample list gave \(groups.count) groups")
        }
        model.preview.select(second.id)
        try await shootLightAndDark("08-preview-one-language", window)

        // Until breaks can be set by hand (PRV-3): every verse of the psalm joins the one before.
        let psalm = model.output?.deck.groups[1].slides.flatMap(\.unitIDs) ?? []
        model.setOverrides(Dictionary(psalm.dropFirst().map { ($0, .joinPrevious) }, uniquingKeysWith: { first, _ in first }),
                           for: groups[1].id)
        try await shootLightAndDark("10-preview-marks", window)

        model.newList()
        model.language2ID = "kjv"
        try await read(Self.twoLanguageList)
        // A part of the cut verse, beside the psalm's slide without a counterpart.
        let cut = model.preview.groups.last?.slides.dropFirst().first
        if let cut { model.preview.select(cut.id) }
        try await shootLightAndDark("09-preview-two-languages", window)
        // The densest state at the smallest window, beside the inspector: the pane is narrower
        // than a thumbnail would like, and the header's names and marks must still fit.
        model.inspectorIsOpen = true
        try await shoot("09-preview-two-languages-inspector-smallest", window, size: Self.smallestWindowSize)
        model.inspectorIsOpen = false
        model.preview.toggleLargeSlide()
        try await shootLightAndDark("11-preview-large", window)
    }

    /// Pastes `list` and reads it, once the theme has been read.
    private func read(_ list: String) async throws {
        await model.settled()
        model.pasteText = list
        guard model.canReadList else { throw Failure(description: "the list can't be read") }
        model.readList()
        await model.settled()
    }

    // MARK: - Steps

    struct Failure: Error, CustomStringConvertible {
        var description: String
    }

    /// The window, once SwiftUI has put the first marked part in it.
    private func mainWindow() async throws -> NSWindow {
        for _ in 0..<100 {
            if let window = regions.window { return window }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw Failure(description: "no window appeared")
    }

    /// The default size, light, on the sharpest screen (the window would otherwise land on any:
    /// a 1x screen draws its controls soft, even at `scale`), and nothing of it saved: no frame,
    /// no restorable state.
    private func prepare(_ window: NSWindow) {
        window.isRestorable = false
        window.setFrameAutosaveName("")
        NSApp.appearance = NSAppearance(named: .aqua)
        let screen = NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor }
        let origin = screen.map { CGPoint(x: $0.visibleFrame.minX, y: $0.visibleFrame.minY) } ?? window.frame.origin
        window.setFrame(CGRect(origin: origin, size: Self.windowSize), display: true)
    }

    /// `<name>` in light mode, then `<name>-dark`.
    private func shootLightAndDark(_ name: String, _ window: NSWindow) async throws {
        try await shoot(name, window)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        try await shoot(name + "-dark", window)
        NSApp.appearance = NSAppearance(named: .aqua)
    }

    /// Waits for the newest plan and for SwiftUI to lay the change out at `size`, then writes the
    /// picture and its regions.
    private func shoot(_ name: String, _ window: NSWindow, size: CGSize = windowSize) async throws {
        await model.settled()
        // SwiftUI applies a change on a later turn of the run loop, and the inspector slides in.
        // The window is kept at `size`: closing the inspector can leave the window wider.
        for _ in 0..<6 {
            try await Task.sleep(for: .milliseconds(100))
            if window.frame.size != size {
                window.setFrame(CGRect(origin: window.frame.origin, size: size), display: false)
            }
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
        }
        guard let frameView = window.contentView?.superview else { throw Failure(description: "the window has no frame view") }
        let bounds = frameView.bounds
        guard let png = Self.picture(of: frameView, in: window)?.representation(using: .png, properties: [:]) else {
            throw Failure(description: "\(name): no picture of the window")
        }
        var frames = regions.frames(in: window)
        frames["toolbar"] = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - window.contentLayoutRect.maxY)
        let file = RegionFile(size: [bounds.width, bounds.height], scale: Self.scale,
                              regions: frames.mapValues { [$0.minX, $0.minY, $0.width, $0.height] })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try png.write(to: folder.appendingPathComponent("\(name).png"))
        try encoder.encode(file).write(to: folder.appendingPathComponent("\(name).regions.json"))
    }

    /// The window's frame view drawn by itself (`cacheDisplay`, which needs no screen recording)
    /// at `scale`, in the window's appearance, over the window's background color: the window
    /// server's materials (the toolbar's and the window's backdrop) aren't drawn by the views and
    /// would be left transparent.
    private static func picture(of frameView: NSView, in window: NSWindow) -> NSBitmapImageRep? {
        let bounds = frameView.bounds
        let pixelsWide = Int((bounds.width * scale).rounded()), pixelsHigh = Int((bounds.height * scale).rounded())
        func bitmap() -> NSBitmapImageRep? {
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: pixelsWide, pixelsHigh: pixelsHigh,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
            // In points, so the views draw at `scale`, not at the window's screen's.
            rep?.size = bounds.size
            return rep
        }
        var drawn: NSBitmapImageRep?
        window.effectiveAppearance.performAsCurrentDrawingAppearance {
            guard let views = bitmap(), let picture = bitmap() else { return }
            guard let context = NSGraphicsContext(bitmapImageRep: picture) else { return }
            frameView.cacheDisplay(in: bounds, to: views)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            NSColor.windowBackgroundColor.setFill()
            bounds.fill()
            views.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
            NSGraphicsContext.restoreGraphicsState()
            drawn = picture
        }
        return drawn
    }

    private func finish(status: Int32) -> Never {
        try? FileManager.default.removeItem(at: cacheFolder)
        exit(status)
    }

    /// `<name>.regions.json`: the window's size and scale, and each named part's frame, in
    /// points, origin top left.
    private struct RegionFile: Encodable {
        var size: [Double]
        var scale: Double
        var regions: [String: [Double]]
    }
}
