import Foundation
import GRDB
import Testing
@testable import Stopwatch

struct TestFolder {
    let directory = FileManager.default.temporaryDirectory
        .appending(component: UUID().uuidString, directoryHint: .isDirectory)

    var file: URL { directory.appending(component: "tracking.sqlite") }

    func database() throws -> DatabaseQueue { try DatabaseQueue(path: file.path) }

    func remove() { try? FileManager.default.removeItem(at: directory) }
}

extension DatabaseQueue {
    func integers(_ sql: String) throws -> [Int64] {
        try read { try Int64.fetchAll($0, sql: sql) }
    }

    func strings(_ sql: String) throws -> [String] {
        try read { try String.fetchAll($0, sql: sql) }
    }

    func execute(_ sql: String) throws {
        try write { try $0.execute(sql: sql) }
    }
}

@Test func initialSchemaMatchesTheDiagramAndEnforcesOneActiveSession() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let store = try SessionStore(directory: folder.directory)
    let empty = try store.restore()
    #expect(empty.names.isEmpty)
    #expect(empty.selected == nil)
    try store.addTask("Writing")
    try store.addTask("Reading")

    let db = try folder.database()
    #expect(try db.strings("SELECT identifier FROM grdb_migrations") == ["v001"])
    #expect(try db.integers("PRAGMA user_version") == [0])
    #expect(try db.integers("PRAGMA application_id") == [0x53545743])
    func columns(_ table: String) throws -> [String] {
        try db.strings("""
            SELECT name || ' ' || type || CASE pk WHEN 1 THEN ' PK' ELSE '' END
            FROM pragma_table_info('\(table)') ORDER BY cid
            """)
    }
    #expect(try columns("grdb_migrations") == ["identifier TEXT PK"])
    #expect(try columns("tasks") == ["id INTEGER PK", "name TEXT", "creation_order INTEGER"])
    #expect(try columns("sessions") == [
        "id INTEGER PK", "task_id INTEGER", "kind TEXT", "started_at REAL", "ended_at REAL",
        "last_saved_at REAL", "elapsed_seconds INTEGER", "planned_seconds INTEGER",
    ])
    let foreignKeys = try db.strings("""
        SELECT "from" || ' -> ' || "table" || '.' || "to" FROM pragma_foreign_key_list('sessions')
        """)
    #expect(foreignKeys == ["task_id -> tasks.id"])
    try db.execute("""
        INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (1, 'work', 0, 0)
        """)
    #expect(throws: DatabaseError.self) {
        try db.execute("""
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at, planned_seconds)
            VALUES (2, 'break', 1, 1, 300)
            """)
    }
    try db.execute("UPDATE sessions SET ended_at = last_saved_at")
    #expect(throws: DatabaseError.self) {
        try db.execute("""
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (2, 'break', 1, 1)
            """)
    }
    #expect(throws: DatabaseError.self) {
        try db.execute("""
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (3, 'work', 1, 1)
            """)
    }
}

@Test func firstGRDBLaunchLeavesTheLegacyStoreAloneAndSubsequentLaunchesRestoreNewTasks() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let legacy = folder.directory.appending(component: "stopwatch.sqlite")
    try FileManager.default.createDirectory(at: folder.directory, withIntermediateDirectories: false)
    let old = try DatabaseQueue(path: legacy.path)
    try old.execute("""
        PRAGMA application_id = 0x53545743;
        PRAGMA user_version = 1;
        CREATE TABLE tasks(id INTEGER PRIMARY KEY, name TEXT, creation_order INTEGER);
        INSERT INTO tasks VALUES (1, 'Old', 0);
        """)
    try old.close()
    let before = try Data(contentsOf: legacy)
    do {
        let store = try SessionStore(directory: folder.directory)
        let saved = try store.restore()
        #expect(saved.names.isEmpty)
        #expect(saved.selected == nil)
        try store.addTask("New")
    }
    for _ in 0..<2 {
        let saved = try SessionStore(directory: folder.directory).restore()
        #expect(saved.names == ["New"])
        #expect(try Data(contentsOf: legacy) == before)
    }
}

@Test func migrationsRunOnceInOrderAndRetryOnlyTheFailedStep() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    do {
        let store = try SessionStore(directory: folder.directory)
        _ = try store.restore()
        try store.addTask("Reading")
    }
    let db = try folder.database()
    let ids = "SELECT identifier FROM grdb_migrations ORDER BY rowid"
    var upgrade = Migrations.migrator
    upgrade.registerMigration("v002") { db in
        try db.execute(sql: "CREATE TABLE history(version INTEGER); INSERT INTO history VALUES (2)")
    }
    var broken = upgrade
    broken.registerMigration("v003") { db in
        try db.execute(sql: "DELETE FROM tasks; SELECT * FROM absent")
    }
    #expect(throws: StorageError.damaged) {
        _ = try SessionStore(directory: folder.directory).restore(migrator: broken)
    }
    #expect(try db.strings(ids) == ["v001", "v002"])
    #expect(try db.strings("SELECT name FROM tasks") == ["Reading"])
    upgrade.registerMigration("v003") { db in
        try db.execute(sql: "INSERT INTO history SELECT version + 1 FROM history")
    }
    for _ in 0..<2 {
        let saved = try SessionStore(directory: folder.directory).restore(migrator: upgrade)
        #expect(saved.names == ["Reading"])
        #expect(try db.strings(ids) == ["v001", "v002", "v003"])
        #expect(try db.integers("SELECT version FROM history ORDER BY rowid") == [2, 3])
    }
    let before = try Data(contentsOf: folder.file)
    #expect(throws: StorageError.newerVersion) {
        _ = try SessionStore(directory: folder.directory).restore()
    }
    #expect(try Data(contentsOf: folder.file) == before)
}

@Test(arguments: [
    "DROP TABLE grdb_migrations",
    "DELETE FROM grdb_migrations",
    "UPDATE grdb_migrations SET identifier = 'v002'",
])
func incompleteHistoryCannotReplayTheInitialMigration(_ change: String) throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try SessionStore(directory: folder.directory).restore()
    try folder.database().execute(change)
    var migrator = Migrations.migrator
    migrator.registerMigration("v002") { db in try db.execute(sql: "DELETE FROM tasks") }
    let before = try Data(contentsOf: folder.file)
    #expect(throws: StorageError.damaged) {
        _ = try SessionStore(directory: folder.directory).restore(migrator: migrator)
    }
    #expect(try Data(contentsOf: folder.file) == before)
}

@Test(arguments: [Data(), Data("not a database".utf8)])
func damagedFilesAreNeverReplaced(_ bytes: Data) throws {
    let folder = TestFolder()
    defer { folder.remove() }
    try FileManager.default.createDirectory(at: folder.directory, withIntermediateDirectories: false)
    try bytes.write(to: folder.file)
    #expect(throws: StorageError.damaged) {
        _ = try SessionStore(directory: folder.directory).restore()
    }
    #expect(try Data(contentsOf: folder.file) == bytes)
}

@Test func unexpectedDatabaseAndInvalidTaskNamesArePreserved() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try SessionStore(directory: folder.directory).restore()
    let db = try folder.database()
    for change in [
        "PRAGMA application_id = 123",
        "PRAGMA application_id = 0x53545743; INSERT INTO tasks(name, creation_order) VALUES (' ', 0)",
        "UPDATE tasks SET name = CAST(x'41FF42' AS TEXT)",
    ] {
        try db.execute(change)
        let before = try Data(contentsOf: folder.file)
        #expect(throws: StorageError.damaged) {
            _ = try SessionStore(directory: folder.directory).restore()
        }
        #expect(try Data(contentsOf: folder.file) == before)
    }
}

@Test func aBusyDatabaseCannotBeRecoveredUntilItsWriterFinishes() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try SessionStore(directory: folder.directory).restore()
    let db = try folder.database()
    try db.write { writer in
        try writer.execute(sql: "INSERT INTO tasks(name, creation_order) VALUES ('Writing', 0)")
        #expect(throws: StorageError.inUse) {
            _ = try SessionStore(directory: folder.directory).restore()
        }
    }
    let restored = try SessionStore(directory: folder.directory).restore()
    #expect(restored.names == ["Writing"])
}

@Test func aReadOnlyStoreFailsWithoutChangingTheFile() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try SessionStore(directory: folder.directory).restore()
    let before = try Data(contentsOf: folder.file)
    try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: folder.file.path)
    #expect(throws: StorageError.unavailable) {
        _ = try SessionStore(directory: folder.directory).restore()
    }
    #expect(try Data(contentsOf: folder.file) == before)
}

@Test func aLinkedFileCannotRedirectRecoveryToAnotherStore() throws {
    let source = TestFolder()
    let alias = TestFolder()
    defer {
        source.remove()
        alias.remove()
    }
    _ = try SessionStore(directory: source.directory).restore()
    let data = try Data(contentsOf: source.file)
    try FileManager.default.createDirectory(at: alias.directory, withIntermediateDirectories: false)
    try FileManager.default.createSymbolicLink(at: alias.file, withDestinationURL: source.file)
    #expect(throws: StorageError.unavailable) {
        _ = try SessionStore(directory: alias.directory).restore()
    }
    #expect(try Data(contentsOf: source.file) == data)
}

@Test func recoveryRejectsAnOpenRowFollowedByALaterSession() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try SessionStore(directory: folder.directory).restore()
    let db = try folder.database()
    try db.execute("""
        INSERT INTO tasks(name, creation_order) VALUES ('Writing', 0);
        INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (1, 'work', 0, 0);
        INSERT INTO sessions(task_id, kind, started_at, ended_at, last_saved_at)
        VALUES (1, 'work', 1, 1, 1);
        """)
    #expect(throws: StorageError.damaged) {
        _ = try SessionStore(directory: folder.directory).restore()
    }
    #expect(try db.integers("SELECT id FROM sessions WHERE ended_at IS NULL") == [1])
}

@Test func aFailedOrAbandonedFirstLaunchLeavesNoFileAndCanRetry() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let files = FileManager.default
    do {
        let abandoned = try SessionStore(directory: folder.directory)
        withExtendedLifetime(abandoned) {}
    }
    #expect(try files.contentsOfDirectory(atPath: folder.directory.path).isEmpty)
    var broken = Migrations.migrator
    broken.registerMigration("v002") { db in try db.execute(sql: "SELECT * FROM missing_table") }
    #expect(throws: StorageError.damaged) {
        _ = try SessionStore(directory: folder.directory).restore(migrator: broken)
    }
    #expect(try files.contentsOfDirectory(atPath: folder.directory.path).isEmpty)
    let store = try SessionStore(directory: folder.directory)
    let saved = try store.restore()
    #expect(saved.names.isEmpty)
    try store.addTask("Planning")
    #expect(try files.contentsOfDirectory(atPath: folder.directory.path) == ["tracking.sqlite"])
}

@MainActor
@Test func aHardLinkCannotRecoverAnotherOwnersRunningSession() throws {
    let source = TestFolder()
    let alias = TestFolder()
    defer {
        source.remove()
        alias.remove()
    }
    let session = try TimerSession(directory: source.directory)
    let start = ContinuousClock.now
    #expect(session.addTask("Writing", at: start))
    session.checkpoint(at: start + .seconds(5))
    try FileManager.default.createDirectory(at: alias.directory, withIntermediateDirectories: false)
    try FileManager.default.linkItem(at: source.file, to: alias.file)
    #expect(throws: StorageError.linked) {
        _ = try TimerSession(directory: alias.directory)
    }
    session.checkpoint(at: start + .seconds(8))
    let db = try source.database()
    #expect(try db.integers("SELECT elapsed_seconds FROM sessions WHERE ended_at IS NULL") == [8])
    #expect(session.finish(at: start + .seconds(10)))
    #expect(try db.integers("SELECT elapsed_seconds FROM sessions WHERE ended_at IS NOT NULL") == [10])
}

@Test func firstLaunchCannotOverwriteAFileThatAppearsDuringMigration() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let store = try SessionStore(directory: folder.directory)
    // A second file appears at the destination after the initial absence check.
    let destination = folder.file
    let original = Data("preserve this file".utf8)
    var migrator = Migrations.migrator
    migrator.registerMigration("v002") { _ in try original.write(to: destination) }
    #expect(throws: StorageError.unavailable) {
        _ = try store.restore(migrator: migrator)
    }
    #expect(try Data(contentsOf: destination) == original)
    let files = try FileManager.default.contentsOfDirectory(atPath: folder.directory.path)
    #expect(files == ["tracking.sqlite"])
}

@MainActor
@Test func aRunningOwnerRefusesAReplacementAtTheSamePath() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let session = try TimerSession(directory: folder.directory)
    #expect(session.addTask("Writing"))
    let replacement = Data("preserve this file".utf8)
    try replacement.write(to: folder.file, options: .atomic)
    #expect(!session.finish())
    #expect(try Data(contentsOf: folder.file) == replacement)
}
