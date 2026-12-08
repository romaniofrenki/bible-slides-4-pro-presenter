import Foundation
import SlidesCore

/// What listing an installed Bible gives, without its verses.
public struct RVBibleMetadata: Equatable, Sendable {
    /// `propresenter:` and the file's name without `.rvbible` (`propresenter:rst-ru`): the same on
    /// every launch and every Mac.
    public var id: String
    public var name: String
    /// The abbreviation (`RST`).
    public var shortName: String
    /// `ru`, `uk`, `en`, or `ZBIBLE_LANGUAGE` as written for any other language.
    public var language: String
    /// The numbering guessed from the language: `rsc` for Russian and Ukrainian, `eng` for any other.
    public var scheme: String

    public init(id: String, name: String, shortName: String, language: String, scheme: String) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.language = language
        self.scheme = scheme
    }
}

/// An installed Bible, read: its data (numbered by the guessed scheme, without corrections) and
/// what was read as a gap, or left out, and why.
public struct RVBible: Sendable {
    public var data: TranslationData
    public var notes: [String]
}

/// Reads ProPresenter's installed Bibles in the older format (a ZIP with `rvmetadata.xml` and a
/// Core Data SQLite file), always through a copy (PL-2): each call copies the original into
/// `<cacheFolder>/bibles/<UUID>/`, reads the copy and removes the folder, so the original is
/// opened only to be copied. The SQLite member is written there as `bible.sqlite3`; a member's
/// own name never reaches the file system. Both functions block while they copy and read (an
/// installed Bible takes a fraction of a second): the catalog calls them off the main actor.
public enum RVBibleReader {
    /// The Bible's ID, name, abbreviation and language, after checking its archive, its metadata
    /// and its database's tables. Reads no verses.
    public static func metadata(installed original: URL, cacheFolder: URL) throws(RVBibleError) -> RVBibleMetadata {
        try throughCopy(of: original, cacheFolder: cacheFolder) { copy throws(RVBibleError) in copy.metadata }
    }

    /// The whole Bible, cleaned with its file's set ([cleaner sets](CleanerSets.swift)).
    public static func read(installed original: URL, cacheFolder: URL) throws(RVBibleError) -> RVBible {
        try throughCopy(of: original, cacheFolder: cacheFolder) { copy throws(RVBibleError) in try copy.bible() }
    }

    /// The folder that holds the copies being read.
    static func copiesFolder(in cacheFolder: URL) -> URL {
        cacheFolder.appendingPathComponent("bibles")
    }

    /// Removes every copy's folder left in `<cacheFolder>/bibles/` by a crash: only entries named
    /// as a UUID that aren't links, never through a link, never inside ProPresenter's folders.
    static func removeLeftoverCopies(cacheFolder: URL) {
        let copies = copiesFolder(in: cacheFolder)
        guard !isLink(copies), (try? OutputLocation.check(copies)) != nil else { return }
        for name in (try? FileManager.default.contentsOfDirectory(atPath: copies.path)) ?? [] where UUID(uuidString: name) != nil {
            let entry = copies.appendingPathComponent(name)
            guard !isLink(entry), (try? OutputLocation.check(entry)) != nil else { continue }
            try? FileManager.default.removeItem(at: entry)
        }
    }

    /// Copies `original` into a new folder, opens the copy, gives it to `body` and removes the folder.
    /// The file a link points to is copied, so the copy is a real one; anything but a regular file,
    /// and a file larger than any archive the reader takes, is refused before anything is copied.
    private static func throughCopy<T>(
        of original: URL, cacheFolder: URL, _ body: (OpenedCopy) throws(RVBibleError) -> T
    ) throws(RVBibleError) -> T {
        let file = original.lastPathComponent
        try refuseInsideProPresenter(cacheFolder)
        let source = original.resolvingSymlinksInPath()
        var info = stat()
        if stat(source.path, &info) == 0 {
            guard info.st_mode & S_IFMT == S_IFREG else { throw .notAFile(file: file) }
            do {
                try ZipArchive.checkSize(Int(info.st_size))
            } catch {
                throw .damaged(file: file, error)
            }
        }
        let folder = try copiesFolderMade(in: cacheFolder, for: file).appendingPathComponent(UUID().uuidString)
        try refuseInsideProPresenter(folder)
        let copy = folder.appendingPathComponent("copy.rvbible")
        let bytes: Data
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        } catch {
            throw .copyFailed(file: file, reason: error.localizedDescription)
        }
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            try FileManager.default.copyItem(at: source, to: copy)
            bytes = try Data(contentsOf: copy)
        } catch {
            throw .copyFailed(file: file, reason: error.localizedDescription)
        }
        let id = "propresenter:" + original.deletingPathExtension().lastPathComponent
        return try body(OpenedCopy(bytes, file: file, id: id, folder: folder))
    }

    /// `<cacheFolder>/bibles`, made when it is missing. Refused when it is a symbolic link (checked
    /// without resolving it, before and after it is made) or lies inside ProPresenter's folders.
    private static func copiesFolderMade(in cacheFolder: URL, for file: String) throws(RVBibleError) -> URL {
        let copies = copiesFolder(in: cacheFolder)
        if isLink(copies) { throw .copiesFolderIsALink(copies.path) }
        try refuseInsideProPresenter(copies)
        do {
            try FileManager.default.createDirectory(at: copies, withIntermediateDirectories: true)
        } catch {
            throw .copyFailed(file: file, reason: error.localizedDescription)
        }
        if isLink(copies) { throw .copiesFolderIsALink(copies.path) }
        return copies
    }

    private static func refuseInsideProPresenter(_ folder: URL) throws(RVBibleError) {
        do {
            try OutputLocation.check(folder)
        } catch {
            throw .refused(error.sentence(file: folder))
        }
    }

    /// Whether `url` itself is a symbolic link (`lstat`: the link is not followed).
    private static func isLink(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && info.st_mode & S_IFMT == S_IFLNK
    }
}

/// A copy, opened: its archive checked, its metadata read and its database's tables checked.
private struct OpenedCopy {
    let metadata: RVBibleMetadata
    /// `ZBIBLE_LANGUAGE` as written.
    let language: String
    let database: SQLiteFile

    /// The tables and the columns the reader reads; nothing else is read.
    private static let tables: [(String, [String])] = [
        ("ZBIBLE", ["ZBIBLE_NAME", "ZBIBLE_ABBREVIATION", "ZBIBLE_LANGUAGE"]),
        ("ZBOOK", ["Z_PK", "ZBOOK_INDEX", "ZBOOK_NAME"]),
        ("ZCHAPTER", ["Z_PK", "ZCHAPTER_NUMBER", "ZTOBOOK"]),
        ("ZVERSE", ["ZVERSE_NUMBER", "ZTOCHAPTER", "ZVERSE_CONTENT"]),
    ]

    init(_ bytes: Data, file: String, id: String, folder: URL) throws(RVBibleError) {
        let archive: ZipArchive
        do {
            archive = try ZipArchive(data: bytes)
        } catch .notAZip {
            throw .notABibleFile(file: file)
        } catch {
            throw .damaged(file: file, error)
        }
        func contents(of member: ZipArchive.Member, name: String) throws(RVBibleError) -> Data {
            do {
                return try archive.data(of: member)
            } catch .encrypted {
                throw .encryptedOrDamaged(name: name)
            } catch {
                throw .damaged(file: file, error)
            }
        }

        let fileName = String(file.dropLast(file.hasSuffix(".rvbible") ? 8 : 0))
        let fromMetadata = try archive.members.first { $0.name == "rvmetadata.xml" }
            .map { member throws(RVBibleError) in MetadataXML(try contents(of: member, name: fileName)) }
        let databases = archive.members.filter { $0.name.lowercased().hasSuffix(".sqlite3") }
        var name = fromMetadata?.name ?? fileName
        guard let member = databases.first else {
            let names = archive.members.map(\.name)
            let newer = names.contains { $0 == "metadata.xml" || $0.hasSuffix("/metadata.xml") }
                && names.contains { $0.split(separator: "/").dropLast().contains { $0.hasPrefix("USX") } }
            guard newer else { throw .notABibleFile(file: file) }
            let dbl = archive.members.first { $0.name == "metadata.xml" || $0.name.hasSuffix("/metadata.xml") }
                .flatMap { try? archive.data(of: $0) }.map(MetadataXML.init)
            throw .newerFormat(name: fromMetadata?.name ?? dbl?.name ?? fileName)
        }
        guard databases.count == 1 else { throw .unknownDatabase(name: name, reason: "more than one .sqlite3 member") }

        // The fixed name: the member's own is never a path.
        let databaseFile = folder.appendingPathComponent("bible.sqlite3")
        do {
            try contents(of: member, name: name).write(to: databaseFile, options: .withoutOverwriting)
        } catch let error as RVBibleError {
            throw error
        } catch {
            throw .copyFailed(file: file, reason: error.localizedDescription)
        }

        var row: (name: String?, abbreviation: String?, language: String?) = (nil, nil, nil)
        do {
            database = try SQLiteFile(databaseFile)
            for (table, columns) in Self.tables {
                switch try database.type(of: table) {
                case nil: throw RVBibleError.unknownDatabase(name: name, reason: "no table \(table)")
                case "table": break
                case let type?: throw RVBibleError.unknownDatabase(name: name, reason: "\(table) is a \(type), not a table")
                }
                let present = try database.columns(of: table)
                if let missing = columns.first(where: { !present.contains($0) }) {
                    throw RVBibleError.unknownDatabase(name: name, reason: "no column \(missing)")
                }
            }
            try database.rows("SELECT ZBIBLE_NAME, ZBIBLE_ABBREVIATION, ZBIBLE_LANGUAGE FROM ZBIBLE LIMIT 1") {
                row = ($0.text(0), $0.text(1), $0.text(2))
            }
        } catch let error as RVBibleError {
            throw error
        } catch {
            throw .encryptedOrDamaged(name: name)
        }

        name = fromMetadata?.name ?? row.name.nonEmpty ?? fileName
        let abbreviation = fromMetadata?.abbreviation ?? row.abbreviation.nonEmpty ?? fileName
        language = row.language ?? ""
        let code = ["Russian": "ru", "Ukrainian": "uk", "English": "en"][language] ?? language
        let scheme = ["Russian", "Ukrainian"].contains(language) ? "rsc" : "eng"
        metadata = RVBibleMetadata(id: id, name: name, shortName: abbreviation, language: code, scheme: scheme)
    }

    // MARK: - The verses

    /// The highest chapter and verse numbers taken (150 chapters in Psalms and 176 verses in Psalm
    /// 119 are the largest real ones), so a damaged file can't make the reader build a huge chapter.
    private static let maxChapter = 200, maxVerse = 300

    func bible() throws(RVBibleError) -> RVBible {
        let name = metadata.name
        var bookNames: [Int: (index: Int, name: String)] = [:]
        var chapterRows: [Int: (book: Int, number: Int)] = [:]
        var verseRows: [(number: Int, chapter: Int, text: String)] = []
        do {
            var seen: Set<Int> = []
            try database.rows("SELECT Z_PK, ZBOOK_INDEX, ZBOOK_NAME FROM ZBOOK") { row in
                guard let index = row.int(1), Book(number: index) != nil, seen.insert(index).inserted, let key = row.int(0) else {
                    throw RVBibleError.unknownBookOrder(name: name)
                }
                bookNames[key] = (index, row.text(2) ?? "")
            }
            try database.rows("SELECT Z_PK, ZCHAPTER_NUMBER, ZTOBOOK FROM ZCHAPTER") { row in
                guard let key = row.int(0), let book = row.int(2), let bookName = bookNames[book]?.name else { return }
                let number = row.int(1) ?? 0
                if number > Self.maxChapter { throw RVBibleError.numberOutOfRange(name: name, place: "\(bookName) \(number)") }
                chapterRows[key] = (book, number)
            }
            try database.rows("SELECT ZVERSE_NUMBER, ZTOCHAPTER, ZVERSE_CONTENT FROM ZVERSE") { row in
                guard let chapter = row.int(1), let place = chapterRows[chapter] else { return }
                let number = row.int(0) ?? 0
                if number > Self.maxVerse, place.number >= 1 {
                    throw RVBibleError.numberOutOfRange(name: name, place: "\(bookNames[place.book]!.name) \(place.number):\(number)")
                }
                verseRows.append((number, chapter, row.text(2) ?? ""))
            }
        } catch let error as RVBibleError {
            throw error
        } catch {
            throw .encryptedOrDamaged(name: name)
        }

        // Book index → chapter number → verse number → the texts given for it; rows with the same
        // chapter number in one book are one chapter.
        var texts: [Int: [Int: [Int: [String]]]] = [:]
        for chapter in chapterRows.values {
            texts[bookNames[chapter.book]!.index, default: [:]][chapter.number, default: [:]] = [:]
        }
        for verse in verseRows {
            let chapter = chapterRows[verse.chapter]!
            texts[bookNames[chapter.book]!.index]![chapter.number]![verse.number, default: []].append(verse.text)
        }

        let cleaner = TextCleaner.forInstalledBible(abbreviation: metadata.shortName, language: language)
        let names = Dictionary(bookNames.values.map { ($0.index, $0.name) }, uniquingKeysWith: { first, _ in first })
        var books: [TranslationData.BookData] = []
        var notes: [String] = []
        var verseCount = 0
        for (index, chapters) in texts.sorted(by: { $0.key < $1.key }) {
            let book = Book(number: index)!, bookName = names[index]!
            for skipped in chapters.keys.filter({ $0 < 1 }).sorted() {
                notes.append("\(bookName) \(skipped) is left out: a chapter numbered \(skipped)")
            }
            guard let last = chapters.keys.max(), last >= 1 else { continue }
            var built: [[String?]] = []
            for number in 1...last {
                guard let verses = chapters[number] else {
                    notes.append("\(bookName) \(number) is missing")
                    built.append([nil])
                    continue
                }
                for skipped in verses.keys.filter({ $0 < 1 }).sorted() {
                    notes.append("\(bookName) \(number):\(skipped) is left out: a verse numbered \(skipped)")
                }
                var chapter: [String?] = [nil]
                for verse in stride(from: 1, through: verses.keys.max() ?? 0, by: 1) {
                    let given = verses[verse] ?? []
                    switch given.count {
                    case 0: notes.append("\(bookName) \(number):\(verse) is missing")
                    case 1: verseCount += 1
                    default: notes.append("\(bookName) \(number):\(verse) is given twice, so it is left out")
                    }
                    chapter.append(given.count == 1 ? given[0] : nil)
                }
                if book.code == "PSA", chapter.count > 1, let verse = chapter[1], let (title, rest) = Self.splitTitle(verse) {
                    chapter[0] = title
                    chapter[1] = rest
                }
                built.append(chapter.enumerated().map { verse, text in
                    text.map { text in
                        let location = VerseLocation(book: book, chapter: number, verse: verse)
                        return (try? cleaner.clean(text, at: location)) ?? text
                    }
                })
            }
            books.append(TranslationData.BookData(code: book.code, name: bookName, chapters: built))
        }
        guard verseCount > 0 else { throw .noVerses(name: name) }

        let info = TranslationInfo(id: metadata.id, name: name, shortName: metadata.shortName, language: metadata.language,
                                   numbering: Numbering(scheme: metadata.scheme, corrections: []))
        return RVBible(data: TranslationData(info: info, books: books), notes: notes)
    }

    /// A Psalm's verse 1 that starts with a closed `^^…^^` block followed by more text: the block
    /// (its title, verse 0) and the rest (verse 1). Nil for a whole-verse title or unpaired marks.
    static func splitTitle(_ verse: String) -> (title: String, rest: String)? {
        let text = verse.drop { $0.isWhitespace }
        guard text.hasPrefix("^^"), let close = text.dropFirst(2).range(of: "^^") else { return nil }
        let title = text[text.index(text.startIndex, offsetBy: 2)..<close.lowerBound]
        let rest = text[close.upperBound...]
        guard !title.allSatisfy(\.isWhitespace), !rest.allSatisfy(\.isWhitespace) else { return nil }
        return (String(title), String(rest))
    }
}

/// The first `name` and `abbreviation` elements of a metadata file (`rvmetadata.xml`, or the
/// newer layout's `metadata.xml`), read in memory. External entities are never resolved.
private final class MetadataXML: NSObject, XMLParserDelegate {
    private(set) var name: String?
    private(set) var abbreviation: String?
    private var element: String?
    private var text = ""

    init(_ data: Data) {
        super.init()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = self
        parser.parse()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        element = elementName
        text = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if elementName == element, !value.isEmpty {
            if elementName == "name", name == nil { name = value }
            if elementName == "abbreviation", abbreviation == nil { abbreviation = value }
        }
        element = nil
    }
}

private extension Optional<String> {
    /// Nil for nil, an empty or a blank string.
    var nonEmpty: String? {
        guard let self, !self.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return self.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
