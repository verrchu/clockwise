import Darwin
import Foundation
import GRDB

enum StorageError: Error {
    case inUse, linked, newerVersion, damaged, unavailable

    init(_ error: Error) {
        if let storage = error as? StorageError {
            self = storage
        } else if let database = error as? DatabaseError {
            switch database.resultCode {
            case .SQLITE_BUSY, .SQLITE_LOCKED: self = .inUse
            case .SQLITE_ERROR, .SQLITE_SCHEMA, .SQLITE_NOTADB, .SQLITE_CORRUPT, .SQLITE_CONSTRAINT:
                self = .damaged
            default: self = .unavailable
            }
        } else {
            self = error is RowDecodingError ? .damaged : .unavailable
        }
    }
}

enum Migrations {
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v001") { db in
            try db.execute(sql: String(decoding: PackageResources.v001_sql, as: UTF8.self))
        }
        return migrator
    }
}

final class SessionStore {
    struct Saved {
        var names: [String] = []
        var totals: [String: Duration] = [:]
        var selected: String?
        var lastSession: Duration = .zero
    }

    private let file: URL
    private let lock: FileHandle
    private var owner: (queue: DatabaseQueue, info: stat)?

    init(directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        // Exclude another Stopwatch process before inspecting any files. The system releases
        // the lock on exit, including a crash. Nothing needs to delete a lock file.
        let descriptor = open(directory.path, O_DIRECTORY | O_RDONLY | O_NOFOLLOW |
                              O_CLOEXEC | O_EXLOCK | O_NONBLOCK)
        guard descriptor >= 0 else {
            throw errno == EWOULDBLOCK ? StorageError.inUse : StorageError.unavailable
        }
        lock = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        file = directory.appending(component: "tracking.sqlite")
    }

    func restore(migrator: DatabaseMigrator = Migrations.migrator) throws -> Saved {
        do {
            let fresh = try fileInfo() == nil ? try create(migrator) : nil
            // A second name for the same database would bypass the directory lock.
            guard let info = try fileInfo() else { throw StorageError.unavailable }
            guard info.st_nlink == 1 else { throw StorageError.linked }
            let queue = try Self.openQueue(file)
            let saved = try fresh ?? Self.load(queue, migrator: migrator)
            owner = (queue, info)
            return saved
        } catch {
            // Do not forward database diagnostics or task data to the UI.
            throw StorageError(error)
        }
    }

    private func fileInfo() throws -> stat? {
        var info = stat()
        if lstat(file.path, &info) != 0 {
            guard errno == ENOENT else { throw StorageError.unavailable }
            return nil
        }
        // A read/write open can silently fall back to a read-only SQLite connection.
        guard info.st_mode & S_IFMT == S_IFREG, access(file.path, W_OK) == 0
        else { throw StorageError.unavailable }
        return info
    }

    private static func openQueue(_ file: URL) throws -> DatabaseQueue {
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA trusted_schema = OFF")
        }
        return try DatabaseQueue(path: file.path, configuration: config)
    }

    private func connection() throws -> DatabaseQueue {
        guard let owner, let info = try fileInfo(),
              info.st_dev == owner.info.st_dev, info.st_ino == owner.info.st_ino
        else { throw StorageError.unavailable }
        // Adding or removing a hard link can invalidate an open macOS SQLite connection.
        // Only the original owner may reconnect, using the same file and journal path.
        if info.st_nlink == owner.info.st_nlink { return owner.queue }
        let reopened = try Self.openQueue(file)
        self.owner = (reopened, info)
        return reopened
    }

    private func create(_ migrator: DatabaseMigrator) throws -> Saved {
        // Stage the initial schema and its journal together, away from the destination.
        let staging = file.deletingLastPathComponent()
            .appending(component: ".initial-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: staging) }
        let temporary = staging.appending(component: file.lastPathComponent)
        let queue = try Self.openQueue(temporary)
        try migrator.migrate(queue)
        let saved = try queue.write { db in try Self.readAndRecover(db) }
        try queue.close()
        guard renamex_np(temporary.path, file.path, UInt32(RENAME_EXCL)) == 0
        else { throw StorageError.unavailable }
        return saved
    }

    private static func load(_ queue: DatabaseQueue, migrator: DatabaseMigrator) throws -> Saved {
        // Before GRDB can create a migration table, verify this is an existing Stopwatch store
        // with a complete prefix of our known history. Never rerun v001 on a damaged file.
        try queue.read { db in
            guard try Int.fetchOne(db, sql: "PRAGMA application_id") == 0x53545743
            else { throw StorageError.damaged }
            let applied = try migrator.appliedIdentifiers(db)
            guard applied.isSubset(of: migrator.migrations) else { throw StorageError.newerVersion }
            guard !applied.isEmpty, applied == Set(migrator.migrations.prefix(applied.count))
            else { throw StorageError.damaged }
        }
        try migrator.migrate(queue)
        return try queue.write { db in try readAndRecover(db) }
    }

    private struct Reading: FetchableRecord {
        let name: String
        let seconds: Int64

        init(row: Row) throws {
            // Reject invalid UTF-8 before a replacement character can change a task's identity.
            let bytes = try row.decode(Data.self, forColumn: "name")
            guard let name = String(validating: bytes, as: UTF8.self) else { throw StorageError.damaged }
            self.name = name
            seconds = try row.decode(forColumn: "seconds")
        }
    }

    private static func readAndRecover(_ db: Database) throws -> Saved {
        guard try String.fetchOne(db, sql: "PRAGMA quick_check(1)") == "ok",
              try Row.fetchOne(db, sql: "PRAGMA foreign_key_check") == nil
        else { throw StorageError.damaged }

        let tasks = try Reading.fetchAll(db, sql: """
            SELECT t.name, COALESCE(SUM(s.elapsed_seconds), 0) AS seconds
            FROM tasks t LEFT JOIN sessions s ON s.task_id = t.id AND s.kind = 'work'
            GROUP BY t.id ORDER BY t.creation_order
            """)
        var saved = Saved()
        for task in tasks {
            // Leave room for future intervals when adding to an Int64 reading.
            guard validatedName(task.name, among: saved.names) == task.name,
                  task.seconds >= 0, task.seconds < Int64.max / 2 else { throw StorageError.damaged }
            saved.names.append(task.name)
            saved.totals[task.name] = .seconds(task.seconds)
        }
        // IDs establish order even when the wall clock moved backwards during a session.
        if let latest = try Reading.fetchOne(db, sql: """
            SELECT t.name, s.elapsed_seconds AS seconds
            FROM sessions s JOIN tasks t ON t.id = s.task_id
            WHERE s.kind = 'work' ORDER BY s.id DESC LIMIT 1
            """) {
            saved.selected = latest.name
            saved.lastSession = .seconds(latest.seconds)
        }
        // Only the latest row can still be open. Its saved duration already counts in full.
        let open = try Bool.fetchAll(db, sql: """
            SELECT id = (SELECT MAX(id) FROM sessions)
            FROM sessions INDEXED BY one_open_session WHERE ended_at IS NULL
            """)
        if !open.isEmpty {
            guard open == [true] else { throw StorageError.damaged }
            try db.execute(sql: "UPDATE sessions SET ended_at = last_saved_at WHERE ended_at IS NULL")
            guard db.changesCount == 1 else { throw StorageError.damaged }
        }
        return saved
    }

    func addTask(_ name: String) throws {
        try connection().write { db in try db.addTask(name) }
    }

    func save(_ timer: Stopwatch, at now: ContinuousClock.Instant, date: Date, ending: Bool) throws {
        try connection().write { db in try db.save(timer, at: now, date: date, ending: ending) }
    }

    func transition(from previous: Stopwatch, to next: Stopwatch, task: String,
                    creatingTask: Bool, at now: ContinuousClock.Instant, date: Date) throws {
        try connection().write { db in
            if creatingTask { try db.addTask(task) }
            try db.save(previous, at: now, date: date, ending: true)
            guard next.isRunning || next.breakStart != nil else { return }
            let planned = next.plannedBreakDuration?.components.seconds
            let timestamp = date.timeIntervalSince1970
            try db.execute(sql: """
                INSERT INTO sessions(task_id, kind, started_at, last_saved_at, planned_seconds)
                SELECT id, ?, ?, ?, ? FROM tasks WHERE name = ?
                """, arguments: [next.isRunning ? "work" : "break", timestamp, timestamp, planned, task])
            guard db.changesCount == 1 else { throw StorageError.damaged }
        }
    }
}

private extension Database {
    func addTask(_ name: String) throws {
        try execute(sql: """
            INSERT INTO tasks(name, creation_order)
            SELECT ?, COALESCE(MAX(creation_order), -1) + 1 FROM tasks
            """, arguments: [name])
        guard changesCount == 1 else { throw StorageError.damaged }
    }

    func save(_ timer: Stopwatch, at now: ContinuousClock.Instant, date: Date, ending: Bool) throws {
        let elapsed: Duration
        switch timer {
        case let .running(since, _, _), let .onBreak(_, since, _):
            elapsed = since.duration(to: now)
        case .paused, .ready: return
        }
        // Checkpoint the displayed whole seconds. A normal stop rounds the original interval once.
        let seconds = ending ? elapsed.roundedSeconds : elapsed.components.seconds
        let timestamp = date.timeIntervalSince1970
        try execute(sql: """
            UPDATE sessions SET elapsed_seconds = ?, last_saved_at = ?, ended_at = ?
            WHERE ended_at IS NULL
            """, arguments: [seconds, timestamp, ending ? timestamp : nil])
        guard changesCount == 1 else { throw StorageError.damaged }
    }
}
