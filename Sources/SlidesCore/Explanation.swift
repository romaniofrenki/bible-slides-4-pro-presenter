import Foundation

/// An error that stops a run (a translation that can't be loaded, a theme that can't be used, a
/// font that isn't installed) and says itself in one plain sentence, where it is defined. The
/// command-line tool prints these words and the app shows them; neither has words of its own
/// for them.
public protocol ExplainedError: Error {
    /// The error in one sentence, starting lowercase. `themeFile`: the name of the theme file the
    /// run reads, for the sentences about the theme; the others leave it out.
    func sentence(themeFile: String) -> String
}

/// A failure that may pass by itself (the network is down, a service is busy), so a run may try
/// again later; any other failure stays until something is changed.
public protocol TransientError: Error {
    /// Whether this value may pass by itself: true unless a type says otherwise, as an enum of a
    /// service's failures does for its lasting cases.
    var isTransient: Bool { get }
}

public extension TransientError {
    var isTransient: Bool { true }
}

/// Any error in one sentence: an explained error's own, else that something unexpected went
/// wrong, with the system's description. Never Swift's description of an error.
public enum Explanation {
    public static func sentence(of error: any Error, themeFile: String) -> String {
        if let error = error as? any ExplainedError { return error.sentence(themeFile: themeFile) }
        return "something unexpected went wrong: \(error.localizedDescription)"
    }

    /// Whether the error may pass by itself: a `TransientError` that says it is, or a failed fetch
    /// of verse text whose underlying error is one.
    public static func isTransient(_ error: any Error) -> Bool {
        if let error = error as? TextFetchError { return isTransient(error.underlying) }
        return (error as? any TransientError)?.isTransient ?? false
    }

    /// `the theme file "Theme"`: how the sentences name the theme file.
    public static func themeFile(_ name: String) -> String {
        "the theme file \"\(name)\""
    }

    /// `A`, `A or B`, `A, B or C`: the one way every sentence of the tool joins names, in the
    /// core's own sentences and in the command-line tool's `did you mean …?`. Empty for none.
    public static func alternatives(_ names: [String]) -> String {
        guard let last = names.last, names.count > 1 else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + " or " + last
    }
}
