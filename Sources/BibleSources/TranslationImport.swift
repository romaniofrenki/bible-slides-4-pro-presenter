import Foundation
import SlidesCore

/// A translation from a file you supply (SRC-5): the app's own translation file (`.json`, written
/// by `TranslationData.encoded()`), a folder of eBible-style USFM files, or a `.zip` of them. A
/// file is read into a draft, checked, and confirmed with the info you give it; keeping it is the
/// store's job. Nothing is written anywhere while a file is read: a ZIP's members are read in
/// memory, and a member's name only chooses it and names it in errors.
public enum TranslationImport {
    /// A file, read: its data (book names included) with the info it proposes, and its counts.
    public struct Draft: Equatable, Sendable {
        /// The name of what was read (`mine.json`, `rus_usfm.zip`), for the sentences.
        public let file: String
        /// The data, with the proposed info.
        public let data: TranslationData

        /// A translation file's own info, edition corrections included; for USFM, the file's name as
        /// the name and a lowercase ID made of it, no abbreviation and no language, numbered `eng`.
        public var proposed: TranslationInfo { data.info }

        public var counts: Counts {
            let chapters = data.books.flatMap(\.chapters)
            return Counts(books: data.books.count, chapters: chapters.count,
                          verses: chapters.map { $0.dropFirst().compactMap { $0 }.count }.reduce(0, +))
        }
    }

    /// What a draft holds (`66 books, 1,189 chapters, 31,102 verses`); a verse is a non-null text
    /// after the chapter's title.
    public struct Counts: Equatable, Sendable {
        public var books: Int
        public var chapters: Int
        public var verses: Int

        public init(books: Int, chapters: Int, verses: Int) {
            self.books = books
            self.chapters = chapters
            self.verses = verses
        }
    }

    /// Reads a folder of `*.usfm` files, a `.zip` of them or a `.json` translation file into a
    /// checked draft: every book one of the 66, once; every chapter and verse number under the caps;
    /// at least one verse with text; the corrections readable by a `VerseMapper` to each scheme.
    public static func read(_ file: URL) throws(TranslationImportError) -> Draft {
        let name = file.lastPathComponent
        let data: TranslationData
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: file.path, isDirectory: &isFolder), isFolder.boolValue {
            data = try usfm(fromFolder: file)
        } else {
            switch file.pathExtension.lowercased() {
            case "json": data = try decodedTranslationFile(file)
            case "zip": data = try usfm(fromZip: file)
            default: throw .notATranslation(file: name)
            }
        }
        try check(data, file: name)
        return Draft(file: name, data: data)
    }

    /// The draft's data with the info you confirmed, after the info's rules: the ID lowercase
    /// letters, digits and `-`, used by no other source (`usedIDs`); the name, abbreviation and
    /// language not blank; the numbering `rsc` or `eng`, its corrections readable.
    public static func confirm(_ draft: Draft, as info: TranslationInfo,
                               usedIDs: Set<String>) throws(TranslationImportError) -> TranslationData {
        guard TranslationStore.isValidID(info.id) else { throw .badID(info.id) }
        func blank(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if blank(info.name) { throw .emptyName }
        if blank(info.shortName) { throw .emptyAbbreviation }
        if blank(info.language) { throw .emptyLanguage }
        guard TranslationCatalog.schemes.contains(info.numbering.scheme) else { throw .unknownScheme(info.numbering.scheme) }
        try checkCorrections(info.numbering, file: draft.file)
        guard !usedIDs.contains(info.id) else { throw .idUsed(info.id) }
        return TranslationData(info: info, books: draft.data.books)
    }

    /// The app's own translation file, whatever its name, read with the draft's checks and its own
    /// info's rules (no other source is asked about its ID): how the store reads an imported file
    /// and the command-line tool a translation given by its path.
    public static func translationFile(at file: URL) throws(TranslationImportError) -> TranslationData {
        let draft = Draft(file: file.lastPathComponent, data: try decodedTranslationFile(file))
        try check(draft.data, file: draft.file)
        return try confirm(draft, as: draft.proposed, usedIDs: [])
    }

    /// `rsc` for Russian and Ukrainian (`ru`, `uk`), `eng` for any other: as for an installed Bible.
    public static func guessedScheme(language: String) -> String {
        ["ru", "uk"].contains(language) ? "rsc" : "eng"
    }

    // MARK: - The formats

    private static func decodedTranslationFile(_ file: URL) throws(TranslationImportError) -> TranslationData {
        guard try fileSize(file) <= ZipArchive.maxTotalSize else {
            throw .tooLarge(file: file.lastPathComponent, limitMB: ZipArchive.maxTotalSize >> 20)
        }
        let bytes = try contents(of: file)
        do {
            return try TranslationData(decoding: bytes)
        } catch let error as DecodingError {
            throw .notATranslationFile(file: file.lastPathComponent, reason: reason(error))
        } catch {
            throw .notATranslationFile(file: file.lastPathComponent, reason: error.localizedDescription)
        }
    }

    /// The folder's `*.usfm` files, read in memory like a ZIP's members; resource forks are left
    /// alone, and no more files, nor larger, than an archive may hold are read.
    private static func usfm(fromFolder folder: URL) throws(TranslationImportError) -> TranslationData {
        let name = folder.lastPathComponent
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { $0.hasSuffix(".usfm") && !isResourceFork($0) }
        guard !names.isEmpty else { throw .noUSFMFiles(file: name) }
        guard names.count <= ZipArchive.maxMembers else { throw .tooManyFiles(file: name, limit: ZipArchive.maxMembers) }
        var texts: [(file: String, text: String)] = []
        var total = 0
        for member in names {
            let url = folder.appendingPathComponent(member)
            let size = try fileSize(url)
            total += size
            guard size <= ZipArchive.maxMemberSize else { throw .tooLarge(file: member, limitMB: ZipArchive.maxMemberSize >> 20) }
            guard total <= ZipArchive.maxTotalSize else { throw .tooLarge(file: name, limitMB: ZipArchive.maxTotalSize >> 20) }
            guard let text = String(data: try contents(of: url), encoding: .utf8) else {
                throw .notText(file: name, member: member)
            }
            texts.append((member, text))
        }
        do {
            return translation(of: try USFMReader.books(from: texts), named: name)
        } catch {
            throw .usfm(file: name, error)
        }
    }

    /// macOS's resource forks, which a Finder copy or a ZIP holds beside each file (`._GEN.usfm`,
    /// `__MACOSX/...`): not text, so never read. `path` is a name or a path inside an archive.
    private static func isResourceFork(_ path: String) -> Bool {
        path.hasPrefix("__MACOSX/") || path.split(separator: "/").last?.hasPrefix("._") == true
    }

    private static func fileSize(_ file: URL) throws(TranslationImportError) -> Int {
        var info = stat()
        guard stat(file.path, &info) == 0 else {
            throw .unreadable(file: file.lastPathComponent, reason: String(cString: strerror(errno)))
        }
        return Int(info.st_size)
    }

    /// The archive's `*.usfm` members, read in memory; macOS's resource forks (`__MACOSX/`, `._*`) are left alone.
    private static func usfm(fromZip file: URL) throws(TranslationImportError) -> TranslationData {
        let name = file.lastPathComponent
        var texts: [(file: String, text: String)] = []
        do {
            try ZipArchive.checkSize(fileSize(file))
            let archive = try ZipArchive(data: contents(of: file))
            for member in archive.members where member.name.hasSuffix(".usfm") {
                guard !isResourceFork(member.name) else { continue }
                guard let text = String(data: try archive.data(of: member), encoding: .utf8) else {
                    throw TranslationImportError.notText(file: name, member: member.name)
                }
                texts.append((member.name, text))
            }
        } catch let error as ZipArchive.Error {
            throw .damaged(file: name, error)
        } catch {
            throw error as! TranslationImportError
        }
        guard !texts.isEmpty else { throw .noUSFMFiles(file: name) }
        do {
            return translation(of: try USFMReader.books(from: texts), named: String(name.dropLast(4)))
        } catch {
            throw .usfm(file: name, error)
        }
    }

    /// The books, each named by its `\toc2`, else its `\h`, else its code, and cleaned of whitespace
    /// only; the proposed info.
    private static func translation(of books: [USFMBook], named name: String) -> TranslationData {
        let data = books.map { usfm in
            let book = Book(code: usfm.code)!   // USFMReader.books returns only the 66 books
            let chapters = usfm.chapters.enumerated().map { chapter, verses in
                verses.enumerated().map { verse, text in
                    text.map { text in
                        let location = VerseLocation(book: book, chapter: chapter + 1, verse: verse)
                        return (try? TextCleaner.importedUSFM.clean(text, at: location)) ?? text
                    }
                }
            }
            return TranslationData.BookData(code: usfm.code, name: usfm.name, chapters: chapters)
        }
        let info = TranslationInfo(id: proposedID(name), name: name, shortName: "", language: "",
                                   numbering: Numbering(scheme: guessedScheme(language: ""), corrections: []))
        return TranslationData(info: info, books: data)
    }

    /// The name lowercased, every run of other characters one `-`; empty when nothing is left.
    private static func proposedID(_ name: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789")
        return name.lowercased().split { !allowed.contains($0) }.joined(separator: "-")
    }

    private static func contents(of file: URL) throws(TranslationImportError) -> Data {
        do {
            return try Data(contentsOf: file)
        } catch {
            throw .unreadable(file: file.lastPathComponent, reason: error.localizedDescription)
        }
    }

    // MARK: - The checks

    private static func check(_ data: TranslationData, file: String) throws(TranslationImportError) {
        var seen: Set<String> = []
        var verses = 0
        for book in data.books {
            guard Book(code: book.code) != nil else { throw .unknownBook(file: file, code: book.code) }
            guard seen.insert(book.code).inserted else { throw .bookTwice(file: file, code: book.code) }
            if book.chapters.count > NumberCaps.chapter {
                throw .numberOutOfRange(file: file, place: "\(book.name) \(book.chapters.count)")
            }
            for (index, chapter) in book.chapters.enumerated() {
                if chapter.count - 1 > NumberCaps.verse {
                    throw .numberOutOfRange(file: file, place: "\(book.name) \(index + 1):\(chapter.count - 1)")
                }
                verses += chapter.dropFirst().count { $0.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? false }
            }
        }
        guard verses > 0 else { throw .noVerses(file: file) }
        // A file's own scheme that isn't one of ours is the info's error, when it is confirmed.
        if TranslationCatalog.schemes.contains(data.info.numbering.scheme) {
            try checkCorrections(data.info.numbering, file: file)
        }
    }

    /// Builds a `VerseMapper` from the numbering to each scheme, so a correction that would fail at
    /// planning is refused now. A number above the caps is refused first: a range such as
    /// `GEN 1:1-999999999` would otherwise be expanded verse by verse.
    private static func checkCorrections(_ numbering: Numbering, file: String) throws(TranslationImportError) {
        for correction in numbering.corrections {
            for entry in [correction.from] + (correction.to.map { [$0] } ?? [])
            where entry.split(whereSeparator: { !$0.isASCII || !$0.isNumber }).contains(where: { (Int($0) ?? .max) > NumberCaps.verse }) {
                throw .badCorrection(file: file, entry: entry)
            }
        }
        for scheme in TranslationCatalog.schemes {
            do {
                _ = try VerseMapper(from: numbering, to: Numbering(scheme: scheme, corrections: []))
            } catch .badEntry(let entry) {
                throw .badCorrection(file: file, entry: entry)
            } catch {
                throw .unknownScheme(numbering.scheme)
            }
        }
    }

    /// The decoder's reason, in the file's own keys: `no "info"`, `"info.id" has the wrong type`.
    private static func reason(_ error: DecodingError) -> String {
        func path(_ keys: [any CodingKey]) -> String {
            keys.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
        }
        switch error {
        case .keyNotFound(let key, let context): return "no \"\(path(context.codingPath + [key]))\""
        case .typeMismatch(_, let context): return "\"\(path(context.codingPath))\" has the wrong type"
        case .valueNotFound(_, let context): return "\"\(path(context.codingPath))\" is empty"
        case .dataCorrupted(let context) where context.codingPath.isEmpty: return "it isn't JSON"
        case .dataCorrupted(let context): return "\"\(path(context.codingPath))\" can't be read"
        @unknown default: return error.localizedDescription
        }
    }
}

/// Why a file you supply can't be imported, or a draft can't be confirmed: one case per cause,
/// each with its sentence. `file` is the name of what was read.
public enum TranslationImportError: ExplainedError, Equatable, Sendable {
    /// The file or folder can't be read: the system's reason.
    case unreadable(file: String, reason: String)
    /// Neither a `.json`, a `.zip` nor a folder.
    case notATranslation(file: String)
    /// A JSON that isn't a translation file: the decoder's reason.
    case notATranslationFile(file: String, reason: String)
    /// A folder or ZIP without `*.usfm` files.
    case noUSFMFiles(file: String)
    /// A file larger than the app reads (a translation file, a file of a folder, or a folder in all): the limit in MB.
    case tooLarge(file: String, limitMB: Int)
    /// A folder of more files than an archive may hold.
    case tooManyFiles(file: String, limit: Int)
    /// The archive's own error.
    case damaged(file: String, ZipArchive.Error)
    /// A USFM member whose bytes aren't UTF-8.
    case notText(file: String, member: String)
    /// The USFM reader's error, with the USFM file and the line.
    case usfm(file: String, USFMError)
    case unknownBook(file: String, code: String)
    case bookTwice(file: String, code: String)
    /// A chapter above 200 or a verse above 300; `place` as `Песни 1:301`, the book by the file's name.
    case numberOutOfRange(file: String, place: String)
    /// An edition correction a `VerseMapper` can't read, or one with a number above the caps.
    case badCorrection(file: String, entry: String)
    case noVerses(file: String)
    /// Confirming: the ID of another source.
    case idUsed(String)
    /// Confirming: an empty ID, or one with characters other than lowercase letters, digits and `-`.
    case badID(String)
    case emptyName
    case emptyAbbreviation
    case emptyLanguage
    /// Confirming: a numbering other than `TranslationCatalog.schemes`.
    case unknownScheme(String)

    public var sentence: String {
        switch self {
        case .unreadable(let file, let reason): "can't read \"\(file)\": \(reason)"
        case .notATranslation(let file): "\"\(file)\" isn't a translation file (.json), a folder of USFM files or a ZIP of them"
        case .notATranslationFile(let file, let reason): "\"\(file)\" isn't a translation file: \(reason)"
        case .noUSFMFiles(let file): "\"\(file)\" holds no USFM files (*.usfm)"
        case .tooLarge(let file, let limit): "\"\(file)\" is larger than \(limit) MB"
        case .tooManyFiles(let file, let limit): "\"\(file)\" has more than \(limit) files"
        case .damaged(let file, let cause): cause.sentence(file: file)
        case .notText(let file, let member): "\"\(file)\" can't be imported: \"\(member)\" isn't UTF-8 text"
        case .usfm(let file, let cause): "\"\(file)\" can't be imported: \(cause.sentence)"
        case .unknownBook(let file, let code): "\"\(file)\" has a book the app doesn't know: \(code)"
        case .bookTwice(let file, let code): "\"\(file)\" gives the book \(code) twice"
        case .numberOutOfRange(let file, let place): "\"\(file)\" has a chapter or verse number the app doesn't take: \(place)"
        case .badCorrection(let file, let entry): "\"\(file)\" has a numbering correction the app can't read: \(entry)"
        case .noVerses(let file): "\"\(file)\" holds no verses"
        case .idUsed(let id): "the ID \"\(id)\" is already used by another translation"
        case .badID(let id) where id.isEmpty: "the ID is empty"
        case .badID(let id): "the ID \"\(id)\" can only have lowercase letters, digits and \"-\""
        case .emptyName: "the name is empty"
        case .emptyAbbreviation: "the abbreviation is empty"
        case .emptyLanguage: "the language is empty"
        case .unknownScheme(let scheme):
            "no numbering \"\(scheme)\"; the numberings: \(TranslationCatalog.schemes.joined(separator: ", "))"
        }
    }

    public func sentence(themeFile: String) -> String { sentence }
}
