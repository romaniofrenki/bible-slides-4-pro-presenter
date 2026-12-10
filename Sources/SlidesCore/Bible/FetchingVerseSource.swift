/// A translation that knows its books, names and verse counts now and fetches its text later
/// (an online translation). Its own `text(at:)` answers nil; `Job.withText` asks it for the
/// verses a job reads before the job is built.
public protocol FetchingVerseSource: VerseSource {
    /// A source holding the text of every chapter `locations` touch, and answering as this one
    /// does everywhere else.
    func withText(of locations: Set<VerseLocation>) async throws -> any VerseSource
}

/// A translation's text couldn't be fetched. Its sentence is the underlying error's.
public struct TextFetchError: ExplainedError {
    /// The ID of the translation whose fetch failed.
    public var translationID: String
    public var underlying: any Error

    public init(translationID: String, underlying: any Error) {
        self.translationID = translationID
        self.underlying = underlying
    }

    public func sentence(themeFile: String) -> String {
        Explanation.sentence(of: underlying, themeFile: themeFile)
    }
}
