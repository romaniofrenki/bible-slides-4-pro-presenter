import AppKit
import SwiftUI

/// The named parts of the window (`review`, `preview`, `inspector`, `paste`, `problem`), so the
/// screenshot walk can say where each is in a picture. Each part carries a plain view of its own
/// size behind it; its frame is read from AppKit when the picture is taken, so a part hosted
/// apart from the rest (the inspector, a split view's pane) is placed in the same window frame.
@MainActor
final class ScreenRegions {
    private var markers: [(name: String, view: WeakView)] = []

    struct WeakView {
        weak var view: NSView?
    }

    func add(_ name: String, _ view: NSView) {
        markers.removeAll { $0.view.view == nil }
        markers.append((name, WeakView(view: view)))
    }

    /// The window the marked parts are in, once one of them is in a window.
    var window: NSWindow? {
        markers.lazy.compactMap { $0.view.view?.window }.first
    }

    /// Each named part shown in `window` now: its frame in points, origin top left of the
    /// window's frame, clipped to it.
    func frames(in window: NSWindow) -> [String: CGRect] {
        let bounds = CGRect(origin: .zero, size: window.frame.size)
        var frames: [String: CGRect] = [:]
        for marker in markers {
            guard let whole = Self.wholeFrame(of: marker.view.view, in: window) else { continue }
            let flipped = whole.intersection(bounds)
            if !flipped.isEmpty { frames[marker.name] = flipped }
        }
        return frames
    }

    /// The named part's whole frame in `window`, as `frames(in:)` gives it but not clipped to the
    /// window (a part sliding in reaches past its edge); nil while it isn't shown there.
    func wholeFrame(of name: String, in window: NSWindow) -> CGRect? {
        markers.lazy.compactMap { $0.name == name ? Self.wholeFrame(of: $0.view.view, in: window) : nil }.first
    }

    private static func wholeFrame(of view: NSView?, in window: NSWindow) -> CGRect? {
        guard let view, view.window === window, !view.isHiddenOrHasHiddenAncestor else { return nil }
        let frame = view.convert(view.bounds, to: nil)
        return CGRect(x: frame.minX, y: window.frame.height - frame.maxY, width: frame.width, height: frame.height)
    }
}

extension EnvironmentValues {
    /// Set only when the app walks its screens; otherwise the parts carry no marker.
    @Entry var screenRegions: ScreenRegions? = nil
}

extension View {
    /// Names this part of the window for the screenshot walk's region files.
    func screenRegion(_ name: String) -> some View {
        modifier(ScreenRegionMarker(name: name))
    }
}

private struct ScreenRegionMarker: ViewModifier {
    let name: String
    @Environment(\.screenRegions) private var regions

    func body(content: Content) -> some View {
        if let regions {
            content.background(MarkerView(name: name, regions: regions))
        } else {
            content
        }
    }
}

/// An empty AppKit view of the part's size, which never takes a click. The window it goes into is
/// kept out of sight (`OutOfSight`) before it shows: SwiftUI puts the parts in first.
private struct MarkerView: NSViewRepresentable {
    let name: String
    let regions: ScreenRegions

    final class Marker: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewWillMove(toWindow window: NSWindow?) {
            super.viewWillMove(toWindow: window)
            if let window { OutOfSight.hide(window) }
        }
    }

    func makeNSView(context: Context) -> NSView {
        let view = Marker()
        regions.add(name, view)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
