import Foundation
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
    /// The saved preset for one language and for two (TH-4), by `StoredPreset.id`; nil: the
    /// built-in one. An ID the store doesn't offer for the theme file falls back to the built-in
    /// (`AppModel.presetInUse(languages:)`).
    public var presetID1: UUID?
    public var presetID2: UUID?

    public init(job: Job, translationIDs: [String], typedInID: String? = nil, presetID1: UUID? = nil, presetID2: UUID? = nil) {
        self.job = job
        self.translationIDs = translationIDs
        self.typedInID = typedInID
        self.presetID1 = presetID1
        self.presetID2 = presetID2
    }
}
