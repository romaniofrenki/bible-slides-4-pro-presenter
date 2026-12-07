import Foundation

/// The core's resource bundle (the bundled translations and the book names), looked for where
/// SwiftPM's generated `Bundle.module` looks, but without its crash: nil when no place holds it,
/// so a tool copied without its bundle can say what is missing.
enum ResourceBundle {
    /// The folder's name: SwiftPM's `<package>_<target>.bundle`.
    static let name = "BibleVersesForProPresenter_SlidesCore.bundle"

    /// Where to look, in `Bundle.module`'s order: an app's resources (`Contents/Resources` of
    /// `Bible Slides.app`), a framework's, and next to a command-line tool.
    static var places: [URL] { places(main: .main) }

    /// The places, with `main` as the program's main bundle.
    static func places(main: Bundle) -> [URL] {
        let override = ProcessInfo.processInfo.environment["PACKAGE_RESOURCE_BUNDLE_PATH"].map(URL.init(fileURLWithPath:))
        return [override, main.resourceURL, Bundle(for: Finder.self).resourceURL, main.bundleURL].compactMap { $0 }
    }

    static let bundle: Bundle? = find(in: places)

    static func find(in places: [URL]) -> Bundle? {
        places.lazy.compactMap { Bundle(url: $0.appendingPathComponent(name)) }.first
    }

    private final class Finder {}
}
