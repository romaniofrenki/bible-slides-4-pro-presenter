import Foundation
import ProPresenterSchema

/// A ProPresenter version: the one written files are stamped with (`target`, PL-3), and the
/// one installed on this Mac, read from its app bundle.
public struct ProPresenterVersion: Equatable, Sendable, Comparable, CustomStringConvertible {
    public var major: Int
    public var minor: Int
    public var patch: Int
    /// The bundle's build number (`CFBundleVersion`).
    public var build: String

    public init(major: Int, minor: Int, patch: Int, build: String) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.build = build
    }

    /// ProPresenter 21.2, the version installed on the development Mac. The one place this
    /// number lives: the writer's `application_info` reads it.
    public static let target = ProPresenterVersion(major: 21, minor: 2, patch: 0, build: "352452646")

    /// `21.2`, or `21.2.1` with a patch; the build is left out.
    public var description: String {
        patch == 0 ? "\(major).\(minor)" : "\(major).\(minor).\(patch)"
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        if (lhs.major, lhs.minor, lhs.patch) != (rhs.major, rhs.minor, rhs.patch) {
            return (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
        }
        return lhs.build.compare(rhs.build, options: .numeric) == .orderedAscending
    }

    // MARK: - The installed version

    /// The Mac's application folders: /Applications and ~/Applications.
    public static let applicationFolders: [URL] = [
        URL(fileURLWithPath: "/Applications"),
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
    ]

    /// The newest ProPresenter among the apps directly in `folders`, or nil when there is none.
    ///
    /// ProPresenter is found by its bundle identifier, because the app's folder name says
    /// nothing about the version (21.2 installs as `ProPresenter 14.20.03.app`). The version
    /// comes from the bundle's `Info.plist`, read only; a bundle whose plist or version can't
    /// be read is skipped.
    public static func installed(in folders: [URL] = applicationFolders) -> ProPresenterVersion? {
        let apps = folders.flatMap { folder in
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            return names.filter { $0.hasSuffix(".app") }.map { folder.appendingPathComponent($0) }
        }
        return apps.compactMap(version(ofApp:)).max()
    }

    /// What the app warns about (PL-3): whether the installed ProPresenter is the target
    /// version. A different build of the same version matches.
    public enum Check: Equatable, Sendable {
        case matches
        case differs(installed: ProPresenterVersion)
        case notInstalled

        /// The version written for, and what this Mac has.
        public var sentence: String {
            let target = "writes for ProPresenter \(ProPresenterVersion.target)"
            return switch self {
            case .matches: "\(target); installed: the same"
            case .differs(let version): "\(target); warning: the installed ProPresenter is \(version)"
            case .notInstalled: "\(target); no ProPresenter is installed on this Mac"
            }
        }
    }

    public static func check(in folders: [URL] = applicationFolders) -> Check {
        guard let installed = installed(in: folders) else { return .notInstalled }
        let same = (installed.major, installed.minor, installed.patch) == (target.major, target.minor, target.patch)
        return same ? .matches : .differs(installed: installed)
    }

    private static let bundleIdentifier = "com.renewedvision.propresenter"

    private static func version(ofApp app: URL) -> ProPresenterVersion? {
        let plist = app.appendingPathComponent("Contents/Info.plist")
        guard
            let data = try? Data(contentsOf: plist),
            let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            info["CFBundleIdentifier"] as? String == bundleIdentifier,
            let short = info["CFBundleShortVersionString"] as? String
        else { return nil }
        let parts = short.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == parts.count, (1...3).contains(numbers.count) else { return nil }
        let padded = numbers + Array(repeating: 0, count: 3 - numbers.count)
        return ProPresenterVersion(
            major: padded[0], minor: padded[1], patch: padded[2],
            build: info["CFBundleVersion"] as? String ?? ""
        )
    }
}

extension RVData_ApplicationInfo {
    /// ProPresenter on macOS at the target version, on the macOS this runs on.
    static var stamp: RVData_ApplicationInfo {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let target = ProPresenterVersion.target
        var info = RVData_ApplicationInfo()
        info.platform = .macos
        info.platformVersion.majorVersion = UInt32(os.majorVersion)
        info.platformVersion.minorVersion = UInt32(os.minorVersion)
        info.platformVersion.patchVersion = UInt32(os.patchVersion)
        info.application = .propresenter
        info.applicationVersion.majorVersion = UInt32(target.major)
        info.applicationVersion.minorVersion = UInt32(target.minor)
        info.applicationVersion.patchVersion = UInt32(target.patch)
        info.applicationVersion.build = target.build
        return info
    }
}
