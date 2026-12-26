import Foundation
import Testing
@testable import Stopwatch

struct TestFolder {
    let directory = FileManager.default.temporaryDirectory
        .appending(component: UUID().uuidString, directoryHint: .isDirectory)

    var file: URL { directory.appending(component: "stopwatch.sqlite") }

    func database() throws -> SQLite { try SQLite(file: file) }

    func remove() { try? FileManager.default.removeItem(at: directory) }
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
    #expect(try db.query("PRAGMA user_version") { $0.integer(0) } == [1])
    #expect(try db.query("PRAGMA application_id") { $0.integer(0) } == [0x53545743])
    func columns(_ table: String) throws -> [String] {
        try db.query("PRAGMA table_info(\(table))") {
            try $0.text(1) + " " + $0.text(2) + ($0.integer(5) == 1 ? " PK" : "")
        }
    }
    #expect(try columns("tasks") == ["id INTEGER PK", "name TEXT", "creation_order INTEGER"])
    #expect(try columns("sessions") == [
        "id INTEGER PK", "task_id INTEGER", "kind TEXT", "started_at REAL", "ended_at REAL",
        "last_saved_at REAL", "elapsed_seconds INTEGER", "planned_seconds INTEGER",
    ])
    let foreignKeys = try db.query("PRAGMA foreign_key_list(sessions)") {
        try $0.text(3) + " -> " + $0.text(2) + "." + $0.text(4)
    }
    #expect(foreignKeys == ["task_id -> tasks.id"])
    try db.execute("""
        INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (1, 'work', 0, 0)
        """)
    #expect(throws: StorageError.damaged) {
        try db.execute("""
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at, planned_seconds)
            VALUES (2, 'break', 1, 1, 300)
            """)
    }
    try db.execute("UPDATE sessions SET ended_at = last_saved_at")
    #expect(throws: StorageError.damaged) {
        try db.execute("""
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (2, 'break', 1, 1)
            """)
    }
    #expect(throws: StorageError.damaged) {
        try db.execute("""
            INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (3, 'work', 1, 1)
            """)
    }
}

@Test func migrationsRunInOrderOnceAndRollBackTogetherOnFailure() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    do {
        let store = try SessionStore(directory: folder.directory)
        _ = try store.restore()
        try store.addTask("Reading")
    }
    let db = try folder.database()
    let scripts = Migrations.scripts + [
        "CREATE TABLE history(version INTEGER); INSERT INTO history VALUES (2);",
        "INSERT INTO history SELECT version + 1 FROM history;",
    ]
    #expect(throws: StorageError.damaged) {
        let broken = scripts + ["DELETE FROM tasks; SELECT * FROM absent;"]
        _ = try SessionStore(directory: folder.directory).restore(migrations: broken)
    }
    #expect(try db.query("PRAGMA user_version") { $0.integer(0) } == [1])
    #expect(try db.query("SELECT name FROM tasks") { try $0.text(0) } == ["Reading"])
    #expect(try db.query("SELECT count(*) FROM sqlite_schema WHERE name='history'") {
        $0.integer(0)
    } == [0])
    for _ in 0..<2 {
        let saved = try SessionStore(directory: folder.directory).restore(migrations: scripts)
        #expect(saved.names == ["Reading"])
        #expect(try db.query("PRAGMA user_version") { $0.integer(0) } == [3])
        #expect(try db.query("SELECT version FROM history ORDER BY rowid") { $0.integer(0) } == [2, 3])
    }
    #expect(throws: StorageError.newerVersion) {
        _ = try SessionStore(directory: folder.directory).restore()
    }
    #expect(try db.query("PRAGMA user_version") { $0.integer(0) } == [3])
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
    ] {
        try db.execute(change)
        let before = try Data(contentsOf: folder.file)
        #expect(throws: StorageError.damaged) {
            _ = try SessionStore(directory: folder.directory).restore()
        }
        #expect(try Data(contentsOf: folder.file) == before)
    }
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
    #expect(try db.query("SELECT id FROM sessions WHERE ended_at IS NULL") { $0.integer(0) } == [1])
}
