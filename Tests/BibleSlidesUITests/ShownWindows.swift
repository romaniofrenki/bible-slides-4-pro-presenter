import AppKit
import CoreGraphics

/// What a person could see of a running app's windows, read from the window server's list
/// (`CGWindowListCopyWindowInfo`, whose frames and alpha need no screen-recording permission).
enum ShownWindows {
    /// A window of the app that showed on a screen: its number, its frame in the window server's
    /// points (origin top left of the main screen) and its alpha.
    struct Sighting: Equatable, CustomStringConvertible {
        var window: Int
        var frame: CGRect
        var alpha: Double
        var description: String { "window \(window) at \(frame), alpha \(alpha)" }
    }

    /// The windows of `pid` in `list` that a person could see: ordered in, not fully transparent,
    /// and with some part on one of `screens`.
    static func sightings(in list: [[String: Any]], of pid: pid_t, screens: [CGRect]) -> [Sighting] {
        list.compactMap { window in
            let alpha = (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            guard (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                  (window[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue == true, alpha > 0,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds),
                  screens.contains(where: { $0.intersects(frame) }) else { return nil }
            let number = (window[kCGWindowNumber as String] as? NSNumber)?.intValue ?? 0
            return Sighting(window: number, frame: frame, alpha: alpha)
        }
    }

    /// The windows of `pid` a person could see now, on the screens attached now.
    static func sightings(of pid: pid_t) -> [Sighting] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return sightings(in: list, of: pid, screens: screens())
    }

    /// Every active display's frame, in the window server's points.
    private static func screens() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return displays.prefix(Int(count)).map(CGDisplayBounds)
    }
}
