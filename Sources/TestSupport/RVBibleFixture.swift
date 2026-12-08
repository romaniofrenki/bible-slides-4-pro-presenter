import Foundation
import SQLite3

/// A made-up ProPresenter Bible in the older format, for tests: a ZIP holding `rvmetadata.xml`
/// and a SQLite file with Core Data's tables, written with the system's SQLite. Only made-up
/// words go in: no installed Bible's text ever enters a test.
public struct RVBibleFixture {
    /// One `ZCHAPTER` row and its `ZVERSE` rows, in the order given.
    public struct Chapter: Sendable {
        public var number: Int
        public var verses: [(number: Int, text: String?)]

        public init(_ number: Int, _ verses: [(Int, String?)]) {
            self.number = number
            self.verses = verses.map { (number: $0.0, text: $0.1) }
        }

        /// Verses 1, 2, … with these texts.
        public init(_ number: Int, texts: [String]) {
            self.init(number, texts.enumerated().map { ($0.offset + 1, $0.element) })
        }
    }

    /// One `ZBOOK` row and its chapters.
    public struct Book: Sendable {
        public var index: Int
        public var name: String
        public var chapters: [Chapter]

        public init(_ index: Int, _ name: String, _ chapters: [Chapter]) {
            self.index = index
            self.name = name
            self.chapters = chapters
        }
    }

    /// The two orders of the installed files' columns: the shared folder's RST and the user's KJ21.
    public enum ColumnOrder {
        case first, second
    }

    /// `ZBIBLE`'s row; nil writes NULL.
    public var bibleName: String? = "Made-up Bible"
    public var abbreviation: String? = "MUB"
    public var language: String? = "Russian"
    /// `rvmetadata.xml`'s `name` and `abbreviation`; nil leaves the member out.
    public var metadata: (name: String, abbreviation: String)? = ("Made-up Bible", "MUB")
    public var books: [Book]
    public var columnOrder = ColumnOrder.first
    /// Run after the rows are written: to drop a table, make a view, and so on.
    public var extraSQL: [String] = []
    /// The SQLite member's name in the archive.
    public var databaseName = "Made-up Bible.sqlite3"
    /// Changes the SQLite member before it is zipped (encrypt, rename, and so on).
    public var changeDatabaseMember: (inout ZipWriter.Member) -> Void = { _ in }
    /// More members, after the two.
    public var extraMembers: [ZipWriter.Member] = []

    public init(books: [Book]) {
        self.books = books
    }

    /// The `.rvbible` file's bytes.
    public func data() -> Data {
        var database = ZipWriter.Member(databaseName, databaseData())
        changeDatabaseMember(&database)
        var members = [database]
        if let metadata {
            let xml = """
                <?xml version="1.0" encoding="utf-8" standalone="no"?>
                <RVBibleMetdata>
                    <name>\(metadata.name)</name>
                    <abbreviation>\(metadata.abbreviation)</abbreviation>
                    <version>1</version>
                    <revision>1</revision>
                    <licenseType>0</licenseType>
                    <license>Made up</license>
                </RVBibleMetdata>
                """
            var member = ZipWriter.Member("rvmetadata.xml", Data(xml.utf8))
            member.flags = 0x08  // As in the installed files: sizes in a data descriptor.
            members.append(member)
        }
        return ZipWriter(members + extraMembers).data()
    }

    /// Writes the file and returns its URL.
    @discardableResult
    public func write(to url: URL) throws -> URL {
        try data().write(to: url)
        return url
    }

    /// The SQLite file's bytes.
    public func databaseData() -> Data {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("rvbible-fixture-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("db.sqlite3")
        var db: OpaquePointer?
        precondition(sqlite3_open(file.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }

        let schema: [String] = switch columnOrder {
        case .first: [
            "CREATE TABLE ZBIBLE ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZBIBLE_PUBLISHER VARCHAR, ZBIBLE_NAME VARCHAR, ZBIBLE_COPYRIGHT VARCHAR, ZBIBLE_CHECKSUM VARCHAR, ZBIBLE_REGISTRATION_NAME VARCHAR, ZBIBLE_LANGUAGE VARCHAR, ZBIBLE_ABBREVIATION VARCHAR, ZBIBLE_REGISTRATION_NUMBER VARCHAR )",
            "CREATE TABLE ZBOOK ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZBOOK_INDEX INTEGER, ZTOBIBLE INTEGER, ZBOOK_NAME VARCHAR, ZBOOK_TESTIMENT VARCHAR )",
            "CREATE TABLE ZCHAPTER ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZCHAPTER_NUMBER INTEGER, ZTOBOOK INTEGER )",
            "CREATE TABLE ZVERSE ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZVERSE_NUMBER INTEGER, ZTOCHAPTER INTEGER, ZVERSE_CONTENT VARCHAR )",
        ]
        case .second: [
            "CREATE TABLE ZBIBLE ( Z_OPT INTEGER, Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, ZBIBLE_LANGUAGE VARCHAR, ZBIBLE_PUBLISHER VARCHAR, ZBIBLE_REGISTRATION_NAME VARCHAR, ZBIBLE_CHECKSUM VARCHAR, ZBIBLE_COPYRIGHT VARCHAR, ZBIBLE_NAME VARCHAR, ZBIBLE_REGISTRATION_NUMBER VARCHAR, ZBIBLE_ABBREVIATION VARCHAR )",
            "CREATE TABLE ZBOOK ( ZBOOK_INDEX INTEGER, Z_PK INTEGER PRIMARY KEY, Z_OPT INTEGER, Z_ENT INTEGER, ZTOBIBLE INTEGER, ZBOOK_TESTIMENT VARCHAR, ZBOOK_NAME VARCHAR )",
            "CREATE TABLE ZCHAPTER ( Z_ENT INTEGER, Z_PK INTEGER PRIMARY KEY, Z_OPT INTEGER, ZCHAPTER_NUMBER INTEGER, ZTOBOOK INTEGER )",
            "CREATE TABLE ZVERSE ( Z_ENT INTEGER, Z_PK INTEGER PRIMARY KEY, Z_OPT INTEGER, ZVERSE_NUMBER INTEGER, ZTOCHAPTER INTEGER, ZVERSE_CONTENT VARCHAR )",
        ]
        }
        let coreData = [
            "CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER PRIMARY KEY, Z_NAME VARCHAR, Z_SUPER INTEGER, Z_MAX INTEGER)",
            "CREATE TABLE Z_METADATA (Z_VERSION INTEGER PRIMARY KEY, Z_UUID VARCHAR(255), Z_PLIST BLOB)",
        ]
        for statement in schema + coreData { execute(db, statement) }

        insert(db, "INSERT INTO ZBIBLE (Z_PK, ZBIBLE_NAME, ZBIBLE_ABBREVIATION, ZBIBLE_LANGUAGE) VALUES (1, ?, ?, ?)",
               [bibleName, abbreviation, language])
        var chapterKey = 0, verseKey = 0
        // Book keys run backwards, so the rows' order is not the books' order.
        for (offset, book) in books.enumerated() {
            let bookKey = 1000 - offset
            insert(db, "INSERT INTO ZBOOK (Z_PK, ZBOOK_INDEX, ZTOBIBLE, ZBOOK_NAME) VALUES (\(bookKey), \(book.index), 1, ?)",
                   [book.name])
            for chapter in book.chapters {
                chapterKey += 1
                execute(db, "INSERT INTO ZCHAPTER (Z_PK, ZCHAPTER_NUMBER, ZTOBOOK) VALUES (\(chapterKey), \(chapter.number), \(bookKey))")
                for verse in chapter.verses {
                    verseKey += 1
                    insert(db, "INSERT INTO ZVERSE (Z_PK, ZVERSE_NUMBER, ZTOCHAPTER, ZVERSE_CONTENT) "
                        + "VALUES (\(verseKey), \(verse.number), \(chapterKey), ?)", [verse.text])
                }
            }
        }
        for statement in extraSQL { execute(db, statement) }
        sqlite3_close(db)
        db = nil
        return try! Data(contentsOf: file)
    }

    private func execute(_ db: OpaquePointer?, _ sql: String) {
        var message: UnsafeMutablePointer<CChar>?
        let status = sqlite3_exec(db, sql, nil, nil, &message)
        precondition(status == SQLITE_OK, "\(sql): \(message.map { String(cString: $0) } ?? "")")
    }

    private func insert(_ db: OpaquePointer?, _ sql: String, _ values: [String?]) {
        var statement: OpaquePointer?
        precondition(sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in values.enumerated() {
            if let value {
                sqlite3_bind_text(statement, Int32(index + 1), value, -1, transient)
            } else {
                sqlite3_bind_null(statement, Int32(index + 1))
            }
        }
        precondition(sqlite3_step(statement) == SQLITE_DONE)
    }
}
