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

/// The timer can accept a switch before SQLite has assigned the new row its ID.
/// Keep a distinct identity until the writer can pair it with the committed row.
struct SessionInterval: Sendable {
    let token = UUID()
    let task: String
    let since: ContinuousClock.Instant
    let plannedSeconds: Int64?
}

enum SessionEvent: Sendable {
    case addTask(String)
    case checkpoint(SessionInterval, at: ContinuousClock.Instant, date: Date)
    case transition(
        from: SessionInterval?, to: SessionInterval?, creatingTask: Bool,
        at: ContinuousClock.Instant, date: Date)
}

actor SessionStore {
    static let directoryName = "com.github.verrchu.clockwise"

    static func storageDirectory(in applicationSupport: URL) -> URL {
        applicationSupport.appending(component: directoryName, directoryHint: .isDirectory)
    }

    // File checks, opening, migration and closing can all block independently of SQL.
    private nonisolated let executor = DispatchSerialQueue(label: "Clockwise.SessionStore")
    nonisolated var unownedExecutor: UnownedSerialExecutor { executor.asUnownedSerialExecutor() }

    struct Saved {
        var names: [String] = []
        var totals: [String: Duration] = [:]
        var selected: String?
        var lastSession: Duration = .zero
    }

    private let directory: URL?
    private let configuration: Configuration
    private lazy var file: URL = {
        let directory = self.directory ?? Self.storageDirectory(in: .applicationSupportDirectory)
        return directory.appending(component: "tracking.sqlite", directoryHint: .notDirectory)
    }()
    private var lock: FileHandle?
    private var owner: (queue: DatabaseQueue, info: stat)?
    private var active: (token: UUID, id: Int64)?

    init(directory: URL? = nil, configuration: Configuration = Configuration()) {
        self.directory = directory
        var config = configuration
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA trusted_schema = OFF")
        }
        self.configuration = config
    }

    private func lockDirectory() throws {
        let directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        // Exclude other copies of the app before inspecting any files. The system releases
        // the lock on exit, including a crash. Nothing needs to delete a lock file.
        let descriptor = open(
            directory.path, O_DIRECTORY | O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_EXLOCK | O_NONBLOCK)
        guard descriptor >= 0 else {
            throw errno == EWOULDBLOCK ? StorageError.inUse : StorageError.unavailable
        }
        lock = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    }

    func restore(migrator: DatabaseMigrator = Migrations.migrator) async throws -> Saved {
        guard lock == nil else { throw StorageError.inUse }
        do {
            try lockDirectory()
            let fresh = try fileInfo() == nil ? try await create(migrator) : nil
            // A second name for the same database would bypass the directory lock.
            guard let info = try fileInfo() else { throw StorageError.unavailable }
            guard info.st_nlink == 1 else { throw StorageError.linked }
            let queue = try openQueue(file)
            let saved =
                if let fresh {
                    fresh
                } else {
                    try await load(queue, migrator: migrator)
                }
            owner = (queue, info)
            return saved
        } catch {
            close()
            // Do not forward database diagnostics or task data to the UI.
            throw StorageError(error)
        }
    }

    // Release GRDB's connection before releasing the directory lock, on this executor.
    func close() {
        owner = nil
        active = nil
        lock = nil
    }

    isolated deinit { close() }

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

    private func openQueue(_ file: URL) throws -> DatabaseQueue {
        try DatabaseQueue(path: file.path, configuration: configuration)
    }

    private func connection() throws -> DatabaseQueue {
        guard let owner, let info = try fileInfo(),
            info.st_dev == owner.info.st_dev, info.st_ino == owner.info.st_ino
        else { throw StorageError.unavailable }
        // Adding or removing a hard link can invalidate an open macOS SQLite connection.
        // Only the original owner may reconnect, using the same file and journal path.
        if info.st_nlink == owner.info.st_nlink { return owner.queue }
        let reopened = try openQueue(file)
        self.owner = (reopened, info)
        return reopened
    }

    private func create(_ migrator: DatabaseMigrator) async throws -> Saved {
        // Stage the initial schema and its journal together, away from the destination.
        let staging = file.deletingLastPathComponent()
            .appending(component: ".initial-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: staging) }
        let temporary = staging.appending(component: file.lastPathComponent)
        let queue = try openQueue(temporary)
        try migrator.migrate(queue)
        let saved = try await queue.write { db in try Self.readAndRecover(db) }
        try queue.close()
        guard renamex_np(temporary.path, file.path, UInt32(RENAME_EXCL)) == 0
        else { throw StorageError.unavailable }
        return saved
    }

    private func load(_ queue: DatabaseQueue, migrator: DatabaseMigrator) async throws -> Saved {
        // Before GRDB can create a migration table, check that this store belongs to the app
        // and has a complete prefix of our known history. Never rerun v001 on a damaged file.
        try await queue.read { db in
            guard try Int.fetchOne(db, sql: "PRAGMA application_id") == 0x5354_5743
            else { throw StorageError.damaged }
            let applied = try migrator.appliedIdentifiers(db)
            guard applied.isSubset(of: migrator.migrations) else { throw StorageError.newerVersion }
            guard !applied.isEmpty, applied == Set(migrator.migrations.prefix(applied.count))
            else { throw StorageError.damaged }
        }
        try migrator.migrate(queue)
        return try await queue.write { db in try Self.readAndRecover(db) }
    }

    private struct Reading: FetchableRecord {
        let name: String
        let seconds: Int64

        init(row: Row) throws {
            // Reject invalid UTF-8 before a replacement character can change a task's identity.
            let bytes = try row.decode(Data.self, forColumn: "name")
            guard let name = String(validating: bytes, as: UTF8.self) else {
                throw StorageError.damaged
            }
            self.name = name
            seconds = try row.decode(forColumn: "seconds")
        }
    }

    private static func readAndRecover(_ db: Database) throws -> Saved {
        guard try String.fetchOne(db, sql: "PRAGMA quick_check(1)") == "ok",
            try Row.fetchOne(db, sql: "PRAGMA foreign_key_check") == nil
        else { throw StorageError.damaged }

        let tasks = try Reading.fetchAll(
            db,
            sql: """
                SELECT t.name, COALESCE(SUM(s.elapsed_seconds), 0) AS seconds
                FROM tasks t LEFT JOIN sessions s ON s.task_id = t.id AND s.kind = 'work'
                GROUP BY t.id ORDER BY t.creation_order
                """)
        var saved = Saved()
        for task in tasks {
            // Leave room for future intervals when adding to an Int64 reading.
            guard validatedName(task.name, among: saved.names) == task.name,
                task.seconds >= 0, task.seconds < Int64.max / 2
            else { throw StorageError.damaged }
            saved.names.append(task.name)
            saved.totals[task.name] = .seconds(task.seconds)
        }
        // IDs establish order even when the wall clock moved backwards during a session.
        if let latest = try Reading.fetchOne(
            db,
            sql: """
                SELECT t.name, s.elapsed_seconds AS seconds
                FROM sessions s JOIN tasks t ON t.id = s.task_id
                WHERE s.kind = 'work' ORDER BY s.id DESC LIMIT 1
                """)
        {
            saved.selected = latest.name
            saved.lastSession = .seconds(latest.seconds)
        }
        // Only the latest row can still be open. Its saved duration already counts in full.
        let open = try Bool.fetchAll(
            db,
            sql: """
                SELECT id = (SELECT MAX(id) FROM sessions)
                FROM sessions INDEXED BY one_open_session WHERE ended_at IS NULL
                """)
        if !open.isEmpty {
            guard open == [true] else { throw StorageError.damaged }
            try db.execute(
                sql: "UPDATE sessions SET ended_at = last_saved_at WHERE ended_at IS NULL")
            guard db.changesCount == 1 else { throw StorageError.damaged }
        }
        return saved
    }

    func workHistory(
        in range: Range<Date>, at now: Date, liveSince: ContinuousClock.Instant? = nil
    ) async throws -> [WorkSession] {
        guard !range.isEmpty else { return [] }
        let projected = WorkSession.projectedStart(at: now, since: liveSince)
        do {
            return try await connection().read { db in
                // If the wall clock moved back past the start, preserve the measured work.
                // Exact timestamps otherwise keep even subsecond switches adjacent.
                try WorkSession.fetchAll(
                    db,
                    sql: """
                        WITH work AS (
                            SELECT id, task_id, started_at, ended_at, elapsed_seconds,
                                   CASE WHEN ended_at <= started_at THEN started_at + elapsed_seconds
                                        ELSE ended_at END AS finish
                            FROM sessions WHERE kind = 'work'
                        )
                        SELECT work.*, tasks.name FROM work JOIN tasks ON tasks.id = work.task_id
                        WHERE (started_at < :upper AND finish > :lower AND finish > started_at)
                           OR (finish IS NULL AND :lower <= :now
                               AND CASE WHEN started_at > :now THEN :projected
                                        ELSE started_at END < :upper)
                        ORDER BY started_at, work.id
                        """,
                    arguments: [
                        "lower": range.lowerBound.timeIntervalSince1970,
                        "upper": range.upperBound.timeIntervalSince1970,
                        "now": now.timeIntervalSince1970,
                        "projected": projected.timeIntervalSince1970,
                    ])
            }
        } catch {
            try Task.checkCancellation()
            throw StorageError(error)
        }
    }

    func apply(_ event: SessionEvent) async throws {
        let current = active
        active = try await connection().write { db in
            switch event {
            case .addTask(let name):
                try db.addTask(name)
                return current
            case .checkpoint(let interval, let now, let date):
                guard let current, current.token == interval.token else {
                    throw StorageError.damaged
                }
                try db.save(interval, id: current.id, at: now, date: date, ending: false)
                return current
            case .transition(let previous, let next, let creatingTask, let now, let date):
                guard current?.token == previous?.token else { throw StorageError.damaged }
                if let current, let previous {
                    try db.save(previous, id: current.id, at: now, date: date, ending: true)
                }
                guard let next else { return nil }
                if creatingTask { try db.addTask(next.task) }
                return (next.token, try db.start(next, date: date))
            }
        }
    }
}

extension Database {
    fileprivate func addTask(_ name: String) throws {
        try execute(
            sql: """
                INSERT INTO tasks(name, creation_order)
                SELECT ?, COALESCE(MAX(creation_order), -1) + 1 FROM tasks
                """, arguments: [name])
        guard changesCount == 1 else { throw StorageError.damaged }
    }

    fileprivate func start(_ interval: SessionInterval, date: Date) throws -> Int64 {
        let kind = interval.plannedSeconds == nil ? "work" : "break"
        let timestamp = date.timeIntervalSince1970
        try execute(
            sql: """
                INSERT INTO sessions(task_id, kind, started_at, last_saved_at, planned_seconds)
                SELECT id, ?, ?, ?, ? FROM tasks WHERE name = ?
                """,
            arguments: [kind, timestamp, timestamp, interval.plannedSeconds, interval.task])
        guard changesCount == 1 else { throw StorageError.damaged }
        return lastInsertedRowID
    }

    fileprivate func save(
        _ interval: SessionInterval, id: Int64, at now: ContinuousClock.Instant,
        date: Date, ending: Bool
    ) throws {
        let elapsed = interval.since.duration(to: now)
        // Checkpoint the displayed whole seconds. A normal stop rounds the original interval once.
        let seconds = ending ? elapsed.roundedSeconds : elapsed.components.seconds
        let timestamp = date.timeIntervalSince1970
        try execute(
            sql: """
                UPDATE sessions SET elapsed_seconds = ?, last_saved_at = ?, ended_at = ?
                WHERE id = ? AND ended_at IS NULL
                """, arguments: [seconds, timestamp, ending ? timestamp : nil, id])
        guard changesCount == 1 else { throw StorageError.damaged }
    }
}
