import SlidesCore

/// What the operator is working on: a plain value, the thing undo restores.
///
/// The selection, the inspector and the Paste screen's text are not part of it: they are where
/// the operator looks, not what they made, so undo never moves them.
public struct Workspace: Equatable, Sendable {
    /// The entries and the list's settings (mode, reference mode, verse numbers).
    public var job: Job
    /// Language 1, and language 2 when one is chosen: one or two bundled translation IDs.
    public var translationIDs: [String]
    /// The translation whose numbering the list is typed in (IN-9); nil: language 1's.
    public var typedInID: String?

    public init(job: Job, translationIDs: [String], typedInID: String? = nil) {
        self.job = job
        self.translationIDs = translationIDs
        self.typedInID = typedInID
    }
}
