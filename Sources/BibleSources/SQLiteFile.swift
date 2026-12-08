import Foundation
import SQLite3

/// A SQLite file opened through the system's library, read-only and immutable (`immutable=1`: SQLite
/// writes no journal and takes no lock) with `trusted_schema` off, so a hostile schema's functions
/// don't run. Only for the reader's own copy.
final class SQLiteFile {
    /// SQLite couldn't open or read the file: encrypted, damaged or not a database.
    struct Failure: Error {}

    /// One result row; columns by their place in the `SELECT`, which names them.
    struct Row {
        fileprivate let statement: OpaquePointer

        func int(_ column: Int32) -> Int? {
            sqlite3_column_type(statement, column) == SQLITE_NULL ? nil : Int(sqlite3_column_int64(statement, column))
        }

        func text(_ column: Int32) -> String? {
            guard let pointer = sqlite3_column_text(statement, column) else { return nil }
            return String(cString: pointer)
        }
    }

    private let db: OpaquePointer

    init(_ file: URL) throws(Failure) {
        var db: OpaquePointer?
        let uri = file.absoluteString + "?immutable=1"
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK, let db else {
            sqlite3_close(db)
            throw Failure()
        }
        self.db = db
        guard sqlite3_exec(db, "PRAGMA trusted_schema = OFF", nil, nil, nil) == SQLITE_OK else { throw Failure() }
    }

    deinit {
        sqlite3_close(db)
    }

    /// Calls `body` with each row of `sql`, which takes no parameters.
    func rows(_ sql: String, _ body: (Row) throws -> Void) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw Failure() }
        defer { sqlite3_finalize(statement) }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: try body(Row(statement: statement))
            case SQLITE_DONE: return
            default: throw Failure()
            }
        }
    }

    /// `table`'s type in the schema (`table`, `view`), nil when the file has no such name.
    func type(of table: String) throws -> String? {
        var type: String?
        try rows("SELECT type FROM sqlite_master WHERE name = '\(table)' COLLATE NOCASE") { type = type ?? $0.text(0) }
        return type
    }

    /// `table`'s column names, upper-cased.
    func columns(of table: String) throws -> Set<String> {
        var names: Set<String> = []
        try rows("PRAGMA table_info(\"\(table)\")") { row in if let name = row.text(1) { names.insert(name.uppercased()) } }
        return names
    }
}
