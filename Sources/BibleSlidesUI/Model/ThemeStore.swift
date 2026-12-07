import Foundation
import ProPresenterFormat

/// Why the theme file can't be used: the file it looked for, and why, in one sentence.
public struct ThemeProblem: Error, Equatable, Sendable {
    public var file: URL
    public var sentence: String

    public init(file: URL, sentence: String) {
        self.file = file
        self.sentence = sentence
    }
}

/// Reads a theme from a copy in the app's cache folder (PL-2): the file itself, which is
/// usually inside ProPresenter's folders, is only ever read, by the copy.
enum ThemeStore {
    /// Copies `file` into `cacheFolder/theme/`, replacing any older copy, and reads the copy.
    static func load(_ file: URL, cacheFolder: URL) -> Result<ProThemeFile, ThemeProblem> {
        let name = "the theme file \"\(file.lastPathComponent)\""
        let cantRead = ThemeProblem(file: file, sentence: "can't read \(name)")
        let folder = cacheFolder.appendingPathComponent("theme", isDirectory: true)
        let copy = folder.appendingPathComponent(file.lastPathComponent)
        let files = FileManager.default
        do {
            if files.fileExists(atPath: folder.path) { try files.removeItem(at: folder) }
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            try files.copyItem(at: file, to: copy)
        } catch {
            return .failure(cantRead)
        }
        do {
            return .success(try ProThemeFile(contentsOf: copy))
        } catch ProThemeFileError.notATheme(let why) {
            return .failure(ThemeProblem(file: file, sentence: "\(name) can't be used: \(why)"))
        } catch {
            return .failure(cantRead)
        }
    }
}
