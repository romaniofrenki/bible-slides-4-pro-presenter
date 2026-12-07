/// What is in one box: one verse, or one part of a verse, per segment. A reference text is
/// one segment without number or ID. How it looks comes from the box's `BoxStyle`; the
/// `Styler` joins the segments into one paragraph.
public struct BoxText: Equatable, Sendable {
    public struct Segment: Equatable, Sendable {
        public var text: String
        /// The verse number shown before the text (OUT-10); nil for a reference or for the
        /// second part of a split verse.
        public var verseNumber: Int?
        /// The verse unit this text belongs to. The writer ignores it.
        public var unitID: VerseUnitID?

        public init(text: String, verseNumber: Int? = nil, unitID: VerseUnitID? = nil) {
            self.text = text
            self.verseNumber = verseNumber
            self.unitID = unitID
        }
    }

    public var segments: [Segment]

    public init(_ segments: [Segment]) {
        self.segments = segments
    }

    /// One segment without number or ID.
    public init(plain: String) {
        self.init([Segment(text: plain)])
    }

    /// An empty box. Not the same as a box the slide doesn't mention.
    public static let empty = BoxText([])

    /// True when nothing would be drawn: no segments, or only empty texts without numbers.
    public var isEmpty: Bool {
        segments.allSatisfy { $0.text.isEmpty && $0.verseNumber == nil }
    }
}
