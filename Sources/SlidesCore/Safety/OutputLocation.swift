import Foundation

/// Where the app may write (PL-2): anywhere but inside ProPresenter's own folders. The
/// command-line tool and the app ask it before they create anything.
public enum OutputLocation {
    public enum Refusal: Error, Equatable {
        /// The path is this protected folder (as `protectedFolders` lists it) or inside it.
        case insideProPresenter(folder: String)
    }

    /// ProPresenter's library, its per-user support folder and its system-wide support folder.
    public static func protectedFolders(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        [
            home.appendingPathComponent("Documents/ProPresenter"),
            home.appendingPathComponent("Library/Application Support/RenewedVision"),
            URL(fileURLWithPath: "/Library/Application Support/RenewedVision"),
        ]
    }

    /// Refuses `url` when it is a protected folder or inside one, however it is written: relative,
    /// with `.` or `..`, through a symbolic link, or in other letter case (the Mac's file system
    /// ignores case). Only reads the file system.
    public static func check(_ url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) throws(Refusal) {
        let target = resolved(url)
        for folder in protectedFolders(home: home) {
            // The folder as written and as resolved: a link inside it may point anywhere, a link
            // to it may come from anywhere.
            let forms = [lexical(folder.path.split(separator: "/").map(String.init)), resolved(folder)]
            if forms.contains(where: { isInside(target, $0) }) {
                throw .insideProPresenter(folder: folder.path)
            }
        }
    }

    /// The absolute path's components with every symbolic link and `..` resolved: the deepest
    /// part that exists is resolved by the file system, the rest is appended by hand.
    private static func resolved(_ url: URL) -> [String] {
        let components = url.absoluteURL.path.split(separator: "/").map(String.init)
        for count in stride(from: components.count, through: 0, by: -1) {
            let prefix = "/" + components.prefix(count).joined(separator: "/")
            guard let real = realPath(prefix) else { continue }
            return lexical(real.split(separator: "/").map(String.init) + components.dropFirst(count))
        }
        return lexical(components)
    }

    private static func realPath(_ path: String) -> String? {
        guard let pointer = realpath(path, nil) else { return nil }
        defer { free(pointer) }
        return String(cString: pointer)
    }

    /// `.` dropped and `..` applied to the components before it.
    private static func lexical(_ components: [String]) -> [String] {
        var result: [String] = []
        for component in components {
            switch component {
            case "", ".": continue
            case "..": _ = result.popLast()
            default: result.append(component)
            }
        }
        return result
    }

    private static func isInside(_ path: [String], _ folder: [String]) -> Bool {
        path.count >= folder.count
            && zip(path, folder).allSatisfy { $0.compare($1, options: .caseInsensitive) == .orderedSame }
    }
}
