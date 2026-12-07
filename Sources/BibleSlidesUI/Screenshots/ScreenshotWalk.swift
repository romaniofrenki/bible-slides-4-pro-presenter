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
    /// The window's size in every picture: the default one.
    static let windowSize = CGSize(width: 1280, height: 800)

    private let model: AppModel
    private let folder: URL
    private let cacheFolder: URL
    let regions = ScreenRegions()

    /// The app's own dependencies, but the settings in memory, the cache in a temporary folder,
    /// and `theme` (only read, through its copy) instead of the default theme when given.
    public static func dependencies(theme: URL?) -> AppModel.Dependencies {
        var dependencies = AppModel.Dependencies.live()
        dependencies.cacheFolder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BibleSlides-screenshots-" + UUID().uuidString, isDirectory: true)
        dependencies.preferences = MemoryDefaults()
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
            model.readList()
            model.selection = model.workspace.job.entries.first?.id
            try await shoot("03-workspace", window)
            NSApp.appearance = NSAppearance(named: .darkAqua)
            try await shoot("03-workspace-dark", window)
            NSApp.appearance = NSAppearance(named: .aqua)
            model.inspectorIsOpen = true
            try await shoot("04-workspace-inspector", window)
            model.inspectorIsOpen = false
            model.chooseThemeFile(cacheFolder.appendingPathComponent("Missing theme/Theme"))
            try await shoot("05-nothing-planned", window)
            model.newList()
            try await shoot("06-paste-no-theme", window)
            finish(status: 0)
        } catch {
            FileHandle.standardError.write(Data("error: the screenshots stopped: \(error)\n".utf8))
            finish(status: 1)
        }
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

    /// The default size, light, and nothing of it saved: no frame, no restorable state.
    private func prepare(_ window: NSWindow) {
        window.isRestorable = false
        window.setFrameAutosaveName("")
        NSApp.appearance = NSAppearance(named: .aqua)
        window.setFrame(CGRect(origin: window.frame.origin, size: Self.windowSize), display: true)
    }

    /// Waits for the newest plan and for SwiftUI to lay the change out, then writes the picture and
    /// its regions.
    private func shoot(_ name: String, _ window: NSWindow) async throws {
        await model.settled()
        // SwiftUI applies a change on a later turn of the run loop, and the inspector slides in.
        // Every picture is of the default size: closing the inspector can leave the window wider.
        for _ in 0..<6 {
            try await Task.sleep(for: .milliseconds(100))
            if window.frame.size != Self.windowSize {
                window.setFrame(CGRect(origin: window.frame.origin, size: Self.windowSize), display: false)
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
        let file = RegionFile(size: [bounds.width, bounds.height], scale: window.backingScaleFactor,
                              regions: frames.mapValues { [$0.minX, $0.minY, $0.width, $0.height] })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try png.write(to: folder.appendingPathComponent("\(name).png"))
        try encoder.encode(file).write(to: folder.appendingPathComponent("\(name).regions.json"))
    }

    /// The window's frame view drawn by itself (`cacheDisplay`, which needs no screen recording),
    /// in the window's appearance, over the window's background color: the window server's
    /// materials (the toolbar's and the window's backdrop) aren't drawn by the views and would
    /// be left transparent.
    private static func picture(of frameView: NSView, in window: NSWindow) -> NSBitmapImageRep? {
        let bounds = frameView.bounds
        var drawn: NSBitmapImageRep?
        window.effectiveAppearance.performAsCurrentDrawingAppearance {
            guard let views = frameView.bitmapImageRepForCachingDisplay(in: bounds),
                  let picture = NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: views.pixelsWide, pixelsHigh: views.pixelsHigh,
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
            // In points before the context is made, so it draws at the window's scale.
            picture.size = bounds.size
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

/// A preferences store that keeps what it is given in memory only, for the screenshot walk: the
/// app's code that remembers settings runs as usual, and nothing reaches the user's preferences.
private final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override func object(forKey defaultName: String) -> Any? { values[defaultName] }
    override func set(_ value: Any?, forKey defaultName: String) { values[defaultName] = value }
    override func set(_ value: Bool, forKey defaultName: String) { values[defaultName] = value }
    override func set(_ value: Int, forKey defaultName: String) { values[defaultName] = value }
    override func set(_ value: Double, forKey defaultName: String) { values[defaultName] = value }
    override func set(_ value: URL?, forKey defaultName: String) { values[defaultName] = value }
    override func removeObject(forKey defaultName: String) { values[defaultName] = nil }
}
