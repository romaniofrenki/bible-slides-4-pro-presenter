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
    /// Copies `file` into `cacheFolder/theme/`, replacing any older copy, and reads the copy; what
    /// stops it is the format module's sentence.
    static func load(_ file: URL, cacheFolder: URL) -> Result<ProThemeFile, ThemeProblem> {
        do {
            return .success(try ProThemeFile.readCopy(of: file, into: cacheFolder.appendingPathComponent("theme", isDirectory: true)))
        } catch {
            return .failure(ThemeProblem(file: file, sentence: error.sentence(themeFile: file.lastPathComponent).capitalizedSentence))
        }
    }
}
