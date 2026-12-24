import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

public struct DatabaseError: Error, CustomStringConvertible {
    public let description: String
}

/// A read-only SQLite file.
///
/// Unchecked because the handle never changes after `init` and SQLite itself serializes
/// calls on a connection opened with `SQLITE_OPEN_FULLMUTEX`.
final class Database: @unchecked Sendable {
    enum Value {
        case int(Int)
        case text(String)
    }

    struct Row {
        fileprivate let statement: OpaquePointer

        func int(_ column: Int32) -> Int { Int(sqlite3_column_int64(statement, column)) }

        func text(_ column: Int32) -> String {
            sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
        }
    }

    private let handle: OpaquePointer

    init(url: URL) throws {
        var handle: OpaquePointer?
        let code = sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil)
        guard code == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw DatabaseError(description: "Can't open \(url.lastPathComponent): \(String(cString: sqlite3_errstr(code)))")
        }
        self.handle = handle
    }

    deinit { sqlite3_close(handle) }

    func query<T>(_ sql: String, _ values: [Value] = [], map: (Row) throws -> T) throws -> [T] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw lastError
        }
        defer { sqlite3_finalize(statement) }

        // SQLITE_TRANSIENT, a C macro Swift can't import: SQLite copies the string.
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in zip(Int32(1)..., values) {
            let code = switch value {
            case .int(let int): sqlite3_bind_int64(statement, index, Int64(int))
            case .text(let text): sqlite3_bind_text(statement, index, text, -1, transient)
            }
            guard code == SQLITE_OK else { throw lastError }
        }

        var rows: [T] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: rows.append(try map(Row(statement: statement)))
            case SQLITE_DONE: return rows
            default: throw lastError
            }
        }
    }

    private var lastError: DatabaseError {
        DatabaseError(description: String(cString: sqlite3_errmsg(handle)))
    }
}
