import Foundation

/// How the app was started: the window, or the walk that writes pictures of its screens.
public enum LaunchOptions: Equatable, Sendable {
    case window
    /// `--screenshots <folder> [--theme <file>] [--bibles <folder>]`: the theme read instead of the
    /// default one; `bibles` holds made-up ProPresenter Bibles for the Translations sheet's pictures
    /// (`ScreenshotWalk.madeUpBibles`), copied into the walk's own ProPresenter folder as it goes.
    case screenshots(folder: URL, theme: URL?, bibles: URL?)

    /// Why the command line can't be read; `message` is the usage.
    public struct Refusal: Error, Equatable {
        public var message: String
    }

    /// Reads `arguments` (the program's name first). Arguments that aren't the app's, such as
    /// those LaunchServices and Xcode add, are ignored.
    public init(arguments: [String]) throws(Refusal) {
        let refusal = Refusal(message: "usage: BibleSlides [--screenshots <folder> [--theme <file>] [--bibles <folder>]]")
        var folder: URL?
        var theme: URL?
        var bibles: URL?
        var rest = arguments.dropFirst()[...]
        while let argument = rest.popFirst() {
            switch argument {
            case "--screenshots", "--theme", "--bibles":
                guard let value = rest.popFirst(), !value.hasPrefix("--") else { throw refusal }
                let url = URL(fileURLWithPath: value)
                switch argument {
                case "--theme": theme = url
                case "--bibles": bibles = url
                default: folder = url
                }
            default:
                continue
            }
        }
        switch (folder, theme ?? bibles) {
        case (let folder?, _): self = .screenshots(folder: folder, theme: theme, bibles: bibles)
        case (nil, nil): self = .window
        case (nil, _?): throw refusal
        }
    }
}
