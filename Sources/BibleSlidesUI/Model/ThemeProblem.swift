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

    /// The format module's sentence for `file`. When the read wasn't allowed (macOS's prompt for
    /// the Documents folder answered `Don't Allow`), choosing the file in the open panel allows it,
    /// and the sentence says so.
    init(file: URL, error: ProThemeFileError) {
        var sentence = error.sentence(themeFile: file.lastPathComponent).capitalizedSentence
        if error == .notAllowed { sentence += "; choosing the file with Choose Theme File… allows it" }
        self.init(file: file, sentence: sentence)
    }
}
