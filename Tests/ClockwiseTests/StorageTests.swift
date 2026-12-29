import Foundation
import GRDB
import Testing

@testable import Clockwise

struct TestFolder {
    let directory = FileManager.default.temporaryDirectory
        .appending(component: UUID().uuidString, directoryHint: .isDirectory)

    var file: URL { directory.appending(component: "tracking.sqlite") }

    func database() throws -> DatabaseQueue { try DatabaseQueue(path: file.path) }

    func restore(migrator: DatabaseMigrator = Migrations.migrator) async throws
        -> SessionStore.Saved
    {
        let store = SessionStore(directory: directory)
        let saved = try await store.restore(migrator: migrator)
        await store.close()
        return saved
    }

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

@Test func initialSchemaMatchesTheDiagramAndEnforcesOneActiveSession() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let store = SessionStore(directory: folder.directory)
    let empty = try await store.restore()
    #expect(empty.names.isEmpty)
    #expect(empty.selected == nil)
    try await store.apply(.addTask("Writing"))
    try await store.apply(.addTask("Reading"))

    let db = try folder.database()
    #expect(try db.strings("SELECT identifier FROM grdb_migrations") == ["v001"])
    #expect(try db.integers("PRAGMA user_version") == [0])
    #expect(try db.integers("PRAGMA application_id") == [0x5354_5743])
    func columns(_ table: String) throws -> [String] {
        try db.strings(
            """
            SELECT name || ' ' || type || CASE pk WHEN 1 THEN ' PK' ELSE '' END
            FROM pragma_table_info('\(table)') ORDER BY cid
            """)
    }
    #expect(try columns("grdb_migrations") == ["identifier TEXT PK"])
    #expect(try columns("tasks") == ["id INTEGER PK", "name TEXT", "creation_order INTEGER"])
    #expect(
        try columns("sessions") == [
            "id INTEGER PK", "task_id INTEGER", "kind TEXT", "started_at REAL", "ended_at REAL",
            "last_saved_at REAL", "elapsed_seconds INTEGER", "planned_seconds INTEGER",
        ])
    let foreignKeys = try db.strings(
        """
        SELECT "from" || ' -> ' || "table" || '.' || "to" FROM pragma_foreign_key_list('sessions')
        """)
    #expect(foreignKeys == ["task_id -> tasks.id"])
    try db.execute(
        """
        INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (1, 'work', 0, 0)
        """)
    #expect(throws: DatabaseError.self) {
        try db.execute(
            """
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at, planned_seconds)
            VALUES (2, 'break', 1, 1, 300)
            """)
    }
    try db.execute("UPDATE sessions SET ended_at = last_saved_at")
    #expect(throws: DatabaseError.self) {
        try db.execute(
            """
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (2, 'break', 1, 1)
            """)
    }
    #expect(throws: DatabaseError.self) {
        try db.execute(
            """
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (3, 'work', 1, 1)
            """)
    }
}

@Test func aNewAppDomainStartsEmptyAndLeavesThePreviousDatabaseAlone() async throws {
    let support = TestFolder()
    defer { support.remove() }
    let previous = support.directory.appending(component: "example.previous")
    let old = SessionStore(directory: previous)
    _ = try await old.restore()
    try await old.apply(.addTask("Past"))
    await old.close()
    let oldFile = previous.appending(component: "tracking.sqlite")
    let before = try Data(contentsOf: oldFile)

    let current = SessionStore.storageDirectory(in: support.directory)
    #expect(current.lastPathComponent == "com.github.verrchu.clockwise")
    #expect(current.deletingLastPathComponent() == support.directory)
    let store = SessionStore(directory: current)
    let empty = try await store.restore()
    #expect(empty.names.isEmpty)
    #expect(empty.selected == nil)
    try await store.apply(.addTask("Current"))
    await store.close()
    let reopened = SessionStore(directory: current)
    #expect(try await reopened.restore().names == ["Current"])
    await reopened.close()
    #expect(try Data(contentsOf: oldFile) == before)
}

@Test func firstGRDBLaunchLeavesTheLegacyStoreAloneAndSubsequentLaunchesRestoreNewTasks()
    async throws
{
    let folder = TestFolder()
    defer { folder.remove() }
    let legacy = folder.directory.appending(component: "legacy.sqlite")
    try FileManager.default.createDirectory(
        at: folder.directory, withIntermediateDirectories: false)
    let old = try DatabaseQueue(path: legacy.path)
    try old.execute(
        """
        PRAGMA application_id = 0x53545743;
        PRAGMA user_version = 1;
        CREATE TABLE tasks(id INTEGER PRIMARY KEY, name TEXT, creation_order INTEGER);
        INSERT INTO tasks VALUES (1, 'Old', 0);
        """)
    try old.close()
    let before = try Data(contentsOf: legacy)
    do {
        let store = SessionStore(directory: folder.directory)
        let saved = try await store.restore()
        #expect(saved.names.isEmpty)
        #expect(saved.selected == nil)
        try await store.apply(.addTask("New"))
        await store.close()
    }
    for _ in 0..<2 {
        let saved = try await folder.restore()
        #expect(saved.names == ["New"])
        #expect(try Data(contentsOf: legacy) == before)
    }
}

@Test func migrationsRunOnceInOrderAndRetryOnlyTheFailedStep() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    do {
        let store = SessionStore(directory: folder.directory)
        _ = try await store.restore()
        try await store.apply(.addTask("Reading"))
        await store.close()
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
    await #expect(throws: StorageError.damaged) {
        _ = try await folder.restore(migrator: broken)
    }
    #expect(try db.strings(ids) == ["v001", "v002"])
    #expect(try db.strings("SELECT name FROM tasks") == ["Reading"])
    upgrade.registerMigration("v003") { db in
        try db.execute(sql: "INSERT INTO history SELECT version + 1 FROM history")
    }
    for _ in 0..<2 {
        let saved = try await folder.restore(migrator: upgrade)
        #expect(saved.names == ["Reading"])
        #expect(try db.strings(ids) == ["v001", "v002", "v003"])
        #expect(try db.integers("SELECT version FROM history ORDER BY rowid") == [2, 3])
    }
    let before = try Data(contentsOf: folder.file)
    await #expect(throws: StorageError.newerVersion) {
        _ = try await folder.restore()
    }
    #expect(try Data(contentsOf: folder.file) == before)
}

@Test(arguments: [
    "DROP TABLE grdb_migrations",
    "DELETE FROM grdb_migrations",
    "UPDATE grdb_migrations SET identifier = 'v002'",
])
func incompleteHistoryCannotReplayTheInitialMigration(_ change: String) async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try await folder.restore()
    try folder.database().execute(change)
    var migrator = Migrations.migrator
    migrator.registerMigration("v002") { db in try db.execute(sql: "DELETE FROM tasks") }
    let before = try Data(contentsOf: folder.file)
    await #expect(throws: StorageError.damaged) {
        _ = try await folder.restore(migrator: migrator)
    }
    #expect(try Data(contentsOf: folder.file) == before)
}

@Test(arguments: [Data(), Data("not a database".utf8)])
func damagedFilesAreNeverReplaced(_ bytes: Data) async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    try FileManager.default.createDirectory(
        at: folder.directory, withIntermediateDirectories: false)
    try bytes.write(to: folder.file)
    await #expect(throws: StorageError.damaged) {
        _ = try await folder.restore()
    }
    #expect(try Data(contentsOf: folder.file) == bytes)
}

@Test func unexpectedDatabaseAndInvalidTaskNamesArePreserved() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try await folder.restore()
    let db = try folder.database()
    for change in [
        "PRAGMA application_id = 123",
        "PRAGMA application_id = 0x53545743; INSERT INTO tasks(name, creation_order) VALUES (' ', 0)",
        "UPDATE tasks SET name = CAST(x'41FF42' AS TEXT)",
    ] {
        try db.execute(change)
        let before = try Data(contentsOf: folder.file)
        await #expect(throws: StorageError.damaged) {
            _ = try await folder.restore()
        }
        #expect(try Data(contentsOf: folder.file) == before)
    }
}

@Test func aBusyDatabaseCannotBeRecoveredUntilItsWriterFinishes() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try await folder.restore()
    var configuration = Configuration()
    configuration.allowsUnsafeTransactions = true
    let db = try DatabaseQueue(path: folder.file.path, configuration: configuration)
    try await db.writeWithoutTransaction { writer in
        try writer.execute(
            sql: "BEGIN; INSERT INTO tasks(name, creation_order) VALUES ('Writing', 0)")
    }
    await #expect(throws: StorageError.inUse) {
        _ = try await folder.restore()
    }
    try await db.writeWithoutTransaction { try $0.execute(sql: "COMMIT") }
    let restored = try await folder.restore()
    #expect(restored.names == ["Writing"])
}

@Test func aReadOnlyStoreFailsWithoutChangingTheFile() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try await folder.restore()
    let before = try Data(contentsOf: folder.file)
    try FileManager.default.setAttributes(
        [.posixPermissions: 0o400], ofItemAtPath: folder.file.path)
    await #expect(throws: StorageError.unavailable) {
        _ = try await folder.restore()
    }
    #expect(try Data(contentsOf: folder.file) == before)
}

@Test func aLinkedFileCannotRedirectRecoveryToAnotherStore() async throws {
    let source = TestFolder()
    let alias = TestFolder()
    defer {
        source.remove()
        alias.remove()
    }
    _ = try await source.restore()
    let data = try Data(contentsOf: source.file)
    try FileManager.default.createDirectory(at: alias.directory, withIntermediateDirectories: false)
    try FileManager.default.createSymbolicLink(at: alias.file, withDestinationURL: source.file)
    await #expect(throws: StorageError.unavailable) {
        _ = try await alias.restore()
    }
    #expect(try Data(contentsOf: source.file) == data)
}

@Test func recoveryRejectsAnOpenRowFollowedByALaterSession() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    _ = try await folder.restore()
    let db = try folder.database()
    try db.execute(
        """
        INSERT INTO tasks(name, creation_order) VALUES ('Writing', 0);
        INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (1, 'work', 0, 0);
        INSERT INTO sessions(task_id, kind, started_at, ended_at, last_saved_at)
        VALUES (1, 'work', 1, 1, 1);
        """)
    await #expect(throws: StorageError.damaged) {
        _ = try await folder.restore()
    }
    #expect(try db.integers("SELECT id FROM sessions WHERE ended_at IS NULL") == [1])
}

@Test func aFailedOrAbandonedFirstLaunchLeavesNoFileAndCanRetry() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let files = FileManager.default
    do {
        let abandoned = SessionStore(directory: folder.directory)
        withExtendedLifetime(abandoned) {}
    }
    #expect(!files.fileExists(atPath: folder.directory.path))
    var broken = Migrations.migrator
    broken.registerMigration("v002") { db in try db.execute(sql: "SELECT * FROM missing_table") }
    await #expect(throws: StorageError.damaged) {
        _ = try await folder.restore(migrator: broken)
    }
    #expect(try files.contentsOfDirectory(atPath: folder.directory.path).isEmpty)
    let store = SessionStore(directory: folder.directory)
    let saved = try await store.restore()
    #expect(saved.names.isEmpty)
    try await store.apply(.addTask("Planning"))
    #expect(try files.contentsOfDirectory(atPath: folder.directory.path) == ["tracking.sqlite"])
}

@MainActor
@Test func aHardLinkCannotRecoverAnotherOwnersRunningSession() async throws {
    let source = TestFolder()
    let alias = TestFolder()
    defer {
        source.remove()
        alias.remove()
    }
    let session = try await TimerSession(directory: source.directory)
    let start = ContinuousClock.now
    #expect(session.addTask("Writing", at: start))
    session.checkpoint(at: start + .seconds(5))
    #expect(await session.flush())
    try FileManager.default.createDirectory(at: alias.directory, withIntermediateDirectories: false)
    try FileManager.default.linkItem(at: source.file, to: alias.file)
    await #expect(throws: StorageError.linked) {
        _ = try await TimerSession(directory: alias.directory)
    }
    session.checkpoint(at: start + .seconds(8))
    #expect(await session.flush())
    let db = try source.database()
    #expect(try db.integers("SELECT elapsed_seconds FROM sessions WHERE ended_at IS NULL") == [8])
    #expect(await session.finish(at: start + .seconds(10)).value)
    #expect(
        try db.integers("SELECT elapsed_seconds FROM sessions WHERE ended_at IS NOT NULL") == [10])
}

@Test func firstLaunchCannotOverwriteAFileThatAppearsDuringMigration() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let store = SessionStore(directory: folder.directory)
    // A second file appears at the destination after the initial absence check.
    let destination = folder.file
    let original = Data("preserve this file".utf8)
    var migrator = Migrations.migrator
    migrator.registerMigration("v002") { _ in try original.write(to: destination) }
    await #expect(throws: StorageError.unavailable) {
        _ = try await store.restore(migrator: migrator)
    }
    #expect(try Data(contentsOf: destination) == original)
    let files = try FileManager.default.contentsOfDirectory(atPath: folder.directory.path)
    #expect(files == ["tracking.sqlite"])
}

@MainActor
@Test func aRunningOwnerRefusesAReplacementAtTheSamePath() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let session = try await TimerSession(directory: folder.directory)
    #expect(session.addTask("Writing"))
    #expect(await session.flush())
    let replacement = Data("preserve this file".utf8)
    try replacement.write(to: folder.file, options: .atomic)
    #expect(await !session.finish().value)
    #expect(try Data(contentsOf: folder.file) == replacement)
}
