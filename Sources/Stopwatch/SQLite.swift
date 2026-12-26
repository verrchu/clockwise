import Darwin
import Foundation
import SQLite3

enum StorageError: Error {
    case inUse, linked, newerVersion, damaged, unavailable

    init(_ result: Int32) {
        switch result {
        case SQLITE_BUSY, SQLITE_LOCKED: self = .inUse
        case SQLITE_ERROR, SQLITE_SCHEMA, SQLITE_NOTADB, SQLITE_CORRUPT, SQLITE_CONSTRAINT:
            self = .damaged
        default: self = .unavailable
        }
    }
}

/// The caller owns the connection and serializes access. No SQLite diagnostics or task data
/// leave this layer on failure.
final class SQLite {
    enum Value {
        case integer(Int64), real(Double), text(String), null
    }

    struct Row {
        fileprivate let statement: OpaquePointer

        func integer(_ index: Int32) -> Int64 { sqlite3_column_int64(statement, index) }

        func text(_ index: Int32) throws -> String {
            guard let bytes = sqlite3_column_text(statement, index) else { throw StorageError.damaged }
            let count = Int(sqlite3_column_bytes(statement, index))
            guard let text = String(validating: UnsafeBufferPointer(start: bytes, count: count),
                                    as: UTF8.self) else { throw StorageError.damaged }
            return text
        }
    }

    private let handle: OpaquePointer

    init(file: URL, create: Bool = false) throws {
        // NOFOLLOW also checks ancestor paths. Foundation may preserve the /var symlink
        // in a temporary directory, so resolve the parent only, never the database file.
        guard let parent = realpath(file.deletingLastPathComponent().path, nil)
        else { throw StorageError.unavailable }
        defer { free(parent) }
        let path = URL(filePath: String(cString: parent)).appending(component: file.lastPathComponent)
        var connection: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW | (create ? SQLITE_OPEN_CREATE : 0)
        let result = sqlite3_open_v2(path.path, &connection, flags, nil)
        guard result == SQLITE_OK, let connection else {
            sqlite3_close(connection)
            throw StorageError(result)
        }
        handle = connection
        // SQLite can silently fall back to a read-only connection.
        guard sqlite3_db_readonly(handle, "main") == 0 else { throw StorageError.unavailable }
        try execute("PRAGMA foreign_keys = ON; PRAGMA trusted_schema = OFF;")
    }

    deinit { sqlite3_close(handle) }

    func transaction<T>(_ body: () throws -> T) throws -> T {
        try execute("BEGIN IMMEDIATE")
        do {
            let result = try body()
            try execute("COMMIT")
            return result
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    /// Run trusted scripts, including migrations containing multiple statements.
    func execute(_ sql: String) throws {
        let result = sqlite3_exec(handle, sql, nil, nil, nil)
        guard result == SQLITE_OK else { throw StorageError(result) }
    }

    func query<T>(_ sql: String, read: (Row) throws -> T) throws -> [T] {
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        var rows: [T] = []
        while true {
            let result = sqlite3_step(statement)
            switch result {
            case SQLITE_ROW: rows.append(try read(Row(statement: statement)))
            case SQLITE_DONE: return rows
            default: throw StorageError(result)
            }
        }
    }

    /// Each tracking change must affect exactly one row.
    func write(_ sql: String, _ values: [Value]) throws {
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            let result: Int32
            switch value {
            case let .integer(seconds): result = sqlite3_bind_int64(statement, index, seconds)
            case let .real(time): result = sqlite3_bind_double(statement, index, time)
            case .null: result = sqlite3_bind_null(statement, index)
            case let .text(name):
                // Copy the full UTF-8 byte sequence before Swift releases its temporary buffer.
                let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                guard let length = Int32(exactly: name.utf8.count) else { throw StorageError.unavailable }
                result = sqlite3_bind_text(statement, index, name, length, transient)
            }
            guard result == SQLITE_OK else { throw StorageError(result) }
        }
        let result = sqlite3_step(statement)
        guard result == SQLITE_DONE else { throw StorageError(result) }
        guard sqlite3_changes(handle) == 1 else { throw StorageError.damaged }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        let result = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        guard result == SQLITE_OK, let statement else { throw StorageError(result) }
        return statement
    }
}
