import Darwin
import Foundation

/// The index in this append-only list plus one is the on-disk schema version.
enum Migrations {
    static let scripts = [
        String(decoding: PackageResources.v001_sql, as: UTF8.self),
    ]

    // Keep migration SQL and its version in the same transaction as validation and recovery.
    static func apply(_ scripts: [String], to db: SQLite, creating: Bool) throws {
        guard let version = try db.query("PRAGMA user_version", read: { $0.integer(0) }).first,
              version >= 0 else { throw StorageError.damaged }
        guard version <= scripts.count else { throw StorageError.newerVersion }
        if version == 0 {
            // SQLite also sees a truncated, zero-byte file as an empty database.
            guard creating else { throw StorageError.damaged }
        } else {
            let identity = try db.query("PRAGMA application_id") { $0.integer(0) }
            guard identity == [0x53545743] else { throw StorageError.damaged }
        }
        for index in scripts.indices where index >= version {
            try db.execute(scripts[index])
            try db.execute("PRAGMA user_version = \(index + 1)")
        }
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
    private var owner: (db: SQLite, info: stat)?

    init(directory: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at: directory, withIntermediateDirectories: true,
                                  attributes: [.posixPermissions: 0o700])
        // Before even checking for a database, exclude another Stopwatch process. The system
        // releases the lock on exit, including a crash. Nothing needs to delete a lock file.
        let descriptor = open(directory.path, O_DIRECTORY | O_RDONLY | O_NOFOLLOW |
                              O_CLOEXEC | O_EXLOCK | O_NONBLOCK)
        guard descriptor >= 0 else {
            throw errno == EWOULDBLOCK ? StorageError.inUse : StorageError.unavailable
        }
        lock = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        file = directory.appending(component: "stopwatch.sqlite")
    }

    func restore(migrations: [String] = Migrations.scripts) throws -> Saved {
        let fresh = try fileInfo() == nil ? try create(migrations: migrations) : nil
        // A hard link in another directory bypasses the directory lock and gives the same
        // database two journal paths. Reject it before opening SQLite or recovering a row.
        guard let info = try fileInfo() else { throw StorageError.unavailable }
        guard info.st_nlink == 1 else { throw StorageError.linked }
        let connection = try SQLite(file: file)
        let saved = try fresh ?? Self.load(connection, creating: false, migrations: migrations)
        owner = (connection, info)
        return saved
    }

    private func fileInfo() throws -> stat? {
        var info = stat()
        if lstat(file.path, &info) != 0 {
            guard errno == ENOENT else { throw StorageError.unavailable }
            return nil
        }
        guard info.st_mode & S_IFMT == S_IFREG else { throw StorageError.unavailable }
        return info
    }

    private func connection() throws -> SQLite {
        guard let owner, let info = try fileInfo(),
              info.st_dev == owner.info.st_dev, info.st_ino == owner.info.st_ino
        else { throw StorageError.unavailable }
        // Adding or removing a hard link can invalidate an open macOS SQLite connection.
        // Only the original owner may reconnect, using the same file and journal path.
        if info.st_nlink == owner.info.st_nlink { return owner.db }
        let reopened = try SQLite(file: file)
        self.owner = (reopened, info)
        return reopened
    }

    private func create(migrations: [String]) throws -> Saved {
        // Keep a failed or interrupted first migration away from the real database path.
        // Stage its journal alongside it and close the connection before the atomic rename.
        let staging = file.deletingLastPathComponent()
            .appending(component: ".initial-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: staging) }
        let temporary = staging.appending(component: file.lastPathComponent)
        let saved = try Self.load(SQLite(file: temporary, create: true),
                                  creating: true, migrations: migrations)
        guard renamex_np(temporary.path, file.path, UInt32(RENAME_EXCL)) == 0
        else { throw StorageError.unavailable }
        return saved
    }

    private static func load(_ database: SQLite, creating: Bool, migrations: [String]) throws -> Saved {
        try database.transaction {
            try Migrations.apply(migrations, to: database, creating: creating)
            guard try database.query("PRAGMA quick_check(1)", read: { try $0.text(0) }) == ["ok"],
                  try database.query("PRAGMA foreign_key_check", read: { _ in true }).isEmpty
            else { throw StorageError.damaged }

            let tasks = try database.query("""
                SELECT t.name, COALESCE(SUM(s.elapsed_seconds), 0)
                FROM tasks t LEFT JOIN sessions s ON s.task_id = t.id AND s.kind = 'work'
                GROUP BY t.id ORDER BY t.creation_order
                """) { (try $0.text(0), $0.integer(1)) }
            var saved = Saved()
            for (name, total) in tasks {
                // Leave room for future intervals when adding to an Int64 reading.
                guard validatedName(name, among: saved.names) == name,
                      total >= 0, total < Int64.max / 2 else { throw StorageError.damaged }
                saved.names.append(name)
                saved.totals[name] = .seconds(total)
            }
            // IDs establish order even when the wall clock moved backwards during a session.
            let latest = try database.query("""
                SELECT t.name, s.elapsed_seconds
                FROM sessions s JOIN tasks t ON t.id = s.task_id
                WHERE s.kind = 'work' ORDER BY s.id DESC LIMIT 1
                """) { (try $0.text(0), $0.integer(1)) }
            if let (name, seconds) = latest.first {
                saved.selected = name
                saved.lastSession = .seconds(seconds)
            }
            try recover(database)
            return saved
        }
    }

    private static func recover(_ database: SQLite) throws {
        // Only the latest row can still be open. Its saved duration already counts in full.
        // Require the unique index before trusting the database to enforce that invariant.
        let open = try database.query("""
            SELECT id = (SELECT MAX(id) FROM sessions)
            FROM sessions INDEXED BY one_open_session WHERE ended_at IS NULL
            """) { $0.integer(0) }
        guard !open.isEmpty else { return }
        guard open == [1] else { throw StorageError.damaged }
        try database.write("UPDATE sessions SET ended_at = last_saved_at WHERE ended_at IS NULL", [])
    }

    func addTask(_ name: String) throws {
        try connection().addTask(name)
    }

    func save(_ timer: Stopwatch, at now: ContinuousClock.Instant, date: Date, ending: Bool) throws {
        try connection().save(timer, at: now, date: date, ending: ending)
    }

    func transition(from previous: Stopwatch, to next: Stopwatch, task: String,
                    creatingTask: Bool, at now: ContinuousClock.Instant, date: Date) throws {
        let database = try connection()
        try database.transaction {
            if creatingTask { try database.addTask(task) }
            try database.save(previous, at: now, date: date, ending: true)
            guard next.isRunning || next.breakStart != nil else { return }
            let planned = next.plannedBreakDuration.map { SQLite.Value.integer($0.components.seconds) }
            let timestamp = SQLite.Value.real(date.timeIntervalSince1970)
            try database.write("""
                INSERT INTO sessions(task_id, kind, started_at, last_saved_at, planned_seconds)
                SELECT id, ?, ?, ?, ? FROM tasks WHERE name = ?
                """, [.text(next.isRunning ? "work" : "break"), timestamp, timestamp,
                      planned ?? .null, .text(task)])
        }
    }
}

private extension SQLite {
    func addTask(_ name: String) throws {
        try write("""
            INSERT INTO tasks(name, creation_order)
            SELECT ?, COALESCE(MAX(creation_order), -1) + 1 FROM tasks
            """, [.text(name)])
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
        let timestamp = SQLite.Value.real(date.timeIntervalSince1970)
        try write("""
            UPDATE sessions SET elapsed_seconds = ?, last_saved_at = ?, ended_at = ?
            WHERE ended_at IS NULL
            """, [.integer(seconds), timestamp, ending ? timestamp : .null])
    }
}
