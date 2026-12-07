import Foundation

/// How the app was started: the window, or the walk that writes pictures of its screens.
public enum LaunchOptions: Equatable, Sendable {
    case window
    /// `--screenshots <folder> [--theme <file>]`: the theme read instead of the default one.
    case screenshots(folder: URL, theme: URL?)

    /// Why the command line can't be read; `message` is the usage.
    public struct Refusal: Error, Equatable {
        public var message: String
    }

    /// Reads `arguments` (the program's name first). Arguments that aren't the app's, such as
    /// those LaunchServices and Xcode add, are ignored.
    public init(arguments: [String]) throws(Refusal) {
        let refusal = Refusal(message: "usage: BibleSlides [--screenshots <folder> [--theme <file>]]")
        var folder: URL?
        var theme: URL?
        var rest = arguments.dropFirst()[...]
        while let argument = rest.popFirst() {
            switch argument {
            case "--screenshots", "--theme":
                guard let value = rest.popFirst(), !value.hasPrefix("--") else { throw refusal }
                let url = URL(fileURLWithPath: value)
                if argument == "--theme" { theme = url } else { folder = url }
            default:
                continue
            }
        }
        switch (folder, theme) {
        case (let folder?, _): self = .screenshots(folder: folder, theme: theme)
        case (nil, nil): self = .window
        case (nil, _?): throw refusal
        }
    }
}
