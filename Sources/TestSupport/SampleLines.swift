extension String {
    /// A one-line raw sample with written `\n`s, turned into lines.
    public var lines: String { replacingOccurrences(of: #"\n"#, with: "\n") }
}
