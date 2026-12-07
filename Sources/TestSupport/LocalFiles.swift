import Foundation

/// Finds gitignored local data (for example under `local/`) from tests, without writing
/// any machine's absolute path into the repo.
public enum LocalFiles {
    /// The URL of a gitignored local file or folder, or nil when it doesn't exist.
    ///
    /// `env` wins when set. Otherwise `relativePath` is resolved against the main checkout:
    /// the package root is found from `filePath` (walk up to the folder that holds Package.swift),
    /// and when that root sits inside a `.worktrees/<name>/` folder, the main checkout two levels up is used.
    public static func url(
        env: String,
        default relativePath: String,
        filePath: String = #filePath,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL? {
        let candidate: URL
        if let path = environment[env], !path.isEmpty {
            candidate = URL(fileURLWithPath: path)
        } else if let checkout = mainCheckout(from: URL(fileURLWithPath: filePath)) {
            candidate = checkout.appendingPathComponent(relativePath)
        } else {
            return nil
        }
        return FileManager.default.fileExists(atPath: candidate.path) ? candidate : nil
    }

    private static func mainCheckout(from file: URL) -> URL? {
        var folder = file.deletingLastPathComponent()
        while !FileManager.default.fileExists(atPath: folder.appendingPathComponent("Package.swift").path) {
            let parent = folder.deletingLastPathComponent()
            guard parent.path != folder.path else { return nil }
            folder = parent
        }
        let container = folder.deletingLastPathComponent()
        return container.lastPathComponent == ".worktrees" ? container.deletingLastPathComponent() : folder
    }
}
