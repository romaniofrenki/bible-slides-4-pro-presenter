import Foundation

extension Job {
    /// The same sources and typed-in source, each `FetchingVerseSource` among them replaced by a
    /// source holding the text this job reads from it, so `build` can run over them unchanged.
    ///
    /// The verses are found by reading every entry as `build` does, through a stand-in for each
    /// translation that records what is asked of it. Sources are matched by their translation's ID:
    /// a translation both shown and typed in is fetched once, for both. All fetches run at once.
    ///
    /// - Throws: `TextFetchError` for the first source, in order (the typed-in one last), whose
    ///   fetch fails. The other fetches are left to finish, not cancelled.
    public func withText(_ sources: [any VerseSource], typedIn: (any VerseSource)?, names: BookNames)
        async throws -> (sources: [any VerseSource], typedIn: (any VerseSource)?) {
        let all = sources + [typedIn].compactMap { $0 }
        var recorders: [String: Recorder] = [:]
        for source in all where recorders[source.translation.id] == nil {
            recorders[source.translation.id] = Recorder(source)
        }
        func recorder(_ source: any VerseSource) -> Recorder { recorders[source.translation.id]! }

        if let reader = typedIn ?? sources.first {
            let parser = ReferenceParser(names: names)
            for entry in entries {
                _ = Self.read(entry.text, parser: parser, typedIn: recorder(reader), sources: sources.map(recorder))
            }
        }

        var fetches: [String: Task<any VerseSource, any Error>] = [:]
        for (id, recorder) in recorders {
            guard let source = recorder.source as? any FetchingVerseSource else { continue }
            let locations = recorder.asked
            fetches[id] = Task { try await source.withText(of: locations) }
        }
        var fetched: [String: any VerseSource] = [:]
        for source in all {
            let id = source.translation.id
            guard fetched[id] == nil, let fetch = fetches[id] else { continue }
            do {
                fetched[id] = try await fetch.value
            } catch {
                throw TextFetchError(translationID: id, underlying: error)
            }
        }
        func replaced(_ source: any VerseSource) -> any VerseSource { fetched[source.translation.id] ?? source }
        return (sources.map(replaced), typedIn.map(replaced))
    }
}

/// A translation as its index tells it: a placeholder text for every verse it has or may have
/// (each chapter's title, and verse 1 up to the chapter's count, gaps included), recording each
/// one asked. Read through it, the list asks what `build` will ask of the fetched source.
private final class Recorder: VerseSource, @unchecked Sendable {
    let source: any VerseSource
    private let lock = NSLock()
    private var recorded: Set<VerseLocation> = []

    init(_ source: any VerseSource) {
        self.source = source
    }

    /// Every verse asked so far.
    var asked: Set<VerseLocation> { lock.withLock { recorded } }

    var translation: TranslationInfo { source.translation }
    func bookName(_ book: Book) -> String? { source.bookName(book) }
    func verseCounts(in book: Book) -> [Int] { source.verseCounts(in: book) }

    func text(at location: VerseLocation) -> String? {
        // A source with its text answers as it is, so a gap there is a gap here too.
        guard source is any FetchingVerseSource else { return source.text(at: location) }
        let counts = source.verseCounts(in: location.book)
        guard counts.indices.contains(location.chapter - 1),
              (0...counts[location.chapter - 1]).contains(location.verse)
        else { return nil }
        lock.withLock { _ = recorded.insert(location) }
        return ""
    }
}
