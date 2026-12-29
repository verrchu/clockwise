import Foundation
import GRDB
import Testing

@testable import Clockwise

@MainActor
@Test func plannedTasksKeepTheirNamesAndOrderWithoutSelectingOne() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let names = ["Édition", "Room 'A'", "Planning 📝"]
    let initial = try await TimerSession(directory: folder.directory)
    for name in names { #expect(initial.addIdleTask(name)) }
    #expect(await initial.finish().value)

    let restored = try await TimerSession(directory: folder.directory)
    #expect(restored.tasks == names)
    #expect(restored.selectedTask == nil)
    #expect(restored.timer == .ready)
    #expect(!restored.addTask(" édition "))
    #expect(try folder.database().integers("SELECT count(*) FROM sessions") == [0])
}

@MainActor
@Test func quittingDuringWorkPreservesIndependentTotalsAndResetsOnlyTheNextSession() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    var wall = Date(timeIntervalSince1970: 90_000)
    let session = try await TimerSession(directory: folder.directory, wallTime: { wall })
    let start = ContinuousClock.now
    #expect(session.addTask("Writing", at: start))
    wall.addTimeInterval(600)
    #expect(session.addTask("Reading", at: start + .seconds(600)))
    wall.addTimeInterval(-3600)
    session.selectTask("Writing", at: start + .seconds(900))
    session.checkpoint(at: start + .seconds(940))
    wall.addTimeInterval(180)
    #expect(await session.finish(at: start + .seconds(1080)).value)

    let db = try folder.database()
    let times = try await db.read { db in
        try Row.fetchAll(
            db,
            sql: """
                SELECT started_at, ended_at, elapsed_seconds FROM sessions ORDER BY id
                """
        ).map { row -> [Double] in [row[0], row[1], row[2]] }
    }
    #expect(times == [[90_000, 90_600, 600], [90_600, 87_000, 300], [87_000, 87_180, 180]])
    // Both rows on each side of a switch use exactly the same timestamp.
    let restored = try await TimerSession(directory: folder.directory)
    #expect(restored.tasks == ["Writing", "Reading"])
    #expect(restored.selectedTask == "Writing")
    #expect(restored.timer == .paused(.init(session: .seconds(180), total: .seconds(780))))
    #expect(restored.total(for: "Reading") == .seconds(300))
    let later = start + .seconds(86_400)
    restored.perform(.start, at: later)
    #expect(restored.reading == .init(session: .zero, total: .seconds(780)))
    restored.perform(.pauseImmediately, at: later + .milliseconds(1500))
    #expect(await restored.finish(at: later + .seconds(100)).value)
    let again = try await TimerSession(directory: folder.directory)
    #expect(again.reading == .init(session: .seconds(2), total: .seconds(782)))
    #expect(again.total(for: "Reading") == .seconds(300))
}

@MainActor
@Test(arguments: [false, true])
func aBreakNeverReplacesTheLastWorkReadingOnLaunch(interrupted: Bool) async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = ContinuousClock.now
    let db: DatabaseQueue
    do {
        let store = SessionStore(directory: folder.directory)
        let session = try await TimerSession(store: store)
        db = try folder.database()
        #expect(session.addTask("Writing", at: start))
        session.perform(.choose, at: start + .seconds(2))
        session.perform(.chooseBreak, at: start + .seconds(3))
        session.perform(.setBreakMinutes(20), at: start + .seconds(4))
        session.checkpoint(at: start + .seconds(5))
        #expect(session.addIdleTask("Reading"))
        #expect(await session.flush())
        #expect(try db.integers("SELECT elapsed_seconds FROM sessions") == [5])
        let breakStart = start + .milliseconds(10_750)
        session.perform(.takeBreak, at: breakStart)
        session.checkpoint(at: breakStart + .seconds(1205))
        if interrupted {
            #expect(await session.flush())
            await store.close()
        } else {
            #expect(await session.finish(at: breakStart + .milliseconds(1_206_500)).value)
        }
    }

    let restored = try await TimerSession(directory: folder.directory)
    #expect(restored.tasks == ["Writing", "Reading"])
    #expect(restored.selectedTask == "Writing")
    #expect(restored.breakDuration == nil)
    #expect(restored.timer == .paused(.init(session: .seconds(11), total: .seconds(11))))
    #expect(try db.strings("SELECT kind FROM sessions ORDER BY id") == ["work", "break"])
    let breaks = try await db.read { db in
        try Row.fetchAll(
            db,
            sql: """
                SELECT planned_seconds, elapsed_seconds FROM sessions
                WHERE kind='break' AND ended_at IS NOT NULL
                """
        ).map { row -> [Int] in [row[0], row[1]] }
    }
    #expect(breaks == [[1200, interrupted ? 1205 : 1207]])
}

@MainActor
@Test func interruptedWorkUsesTheLastCheckpointOnceAndRejectsAnotherCopy() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = ContinuousClock.now
    var date = Date(timeIntervalSince1970: 0)
    do {
        let store = SessionStore(directory: folder.directory)
        let session = try await TimerSession(store: store, wallTime: { date })
        session.addTask("Writing", at: start)
        session.perform(.pauseImmediately, at: start + .seconds(600))
        session.perform(.start, at: start + .seconds(700))
        date = Date(timeIntervalSince1970: 45)
        session.checkpoint(at: start + .seconds(745))
        await #expect(throws: StorageError.inUse) {
            _ = try await TimerSession(directory: folder.directory)
        }
        date = Date(timeIntervalSince1970: 180)
        session.checkpoint(at: start + .seconds(880))
        #expect(await session.flush())
        let open = try folder.database().integers(
            """
            SELECT elapsed_seconds FROM sessions WHERE ended_at IS NULL
            """)
        #expect(open == [180])
        // Releasing storage without a final save leaves the last checkpoint open.
        await store.close()
    }
    for _ in 0..<2 {
        let restored = try await TimerSession(directory: folder.directory)
        #expect(restored.timer == .paused(.init(session: .seconds(180), total: .seconds(780))))
        #expect(await restored.finish().value)
        let ends = try folder.database().integers("SELECT ended_at FROM sessions ORDER BY id")
        #expect(ends == [0, 180])
    }
}

@MainActor
@Test func failureRollsBackASwitchAndRetryUsesTheOriginalInstant() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = ContinuousClock.now
    var date = Date(timeIntervalSince1970: 0)
    let session = try await TimerSession(directory: folder.directory, wallTime: { date })
    session.addTask("Writing", at: start)
    #expect(await session.flush())
    let db = try folder.database()
    try db.execute(
        """
        CREATE TRIGGER reject_start BEFORE INSERT ON sessions BEGIN
            SELECT RAISE(FAIL, 'test');
        END;
        """)
    date = Date(timeIntervalSince1970: 10)
    var attempts = 0
    session.retrySave = {
        attempts += 1
        #expect((try? db.strings("SELECT name FROM tasks")) == ["Writing"])
        #expect((try? db.integers("SELECT count(*) FROM sessions WHERE ended_at IS NULL")) == [1])
        date.addTimeInterval(30)
        return (try? db.execute("DROP TRIGGER reject_start")) != nil
    }
    #expect(session.addTask("Reading", at: start + .seconds(10)))
    #expect(await session.flush())
    #expect(attempts == 1)
    #expect(session.selectedTask == "Reading")
    let times = try await db.read { db in
        try Row.fetchAll(db, sql: "SELECT started_at, last_saved_at FROM sessions ORDER BY id")
            .map { row -> [Double] in [row[0], row[1]] }
    }
    #expect(times == [[0, 10], [10, 10]])
    #expect(session.total(for: "Writing") == .seconds(10))
    #expect(await session.finish(at: start + .seconds(40)).value)
    let reopened = try await TimerSession(directory: folder.directory)
    #expect(reopened.reading == .init(session: .seconds(30), total: .seconds(30)))
    #expect(reopened.total(for: "Writing") == .seconds(10))
}

@MainActor
@Test func realTicksUpdateOneRowPerPeriodAndStopWhilePaused() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let session = try await TimerSession(directory: folder.directory)
    let db = try folder.database()
    func active() throws -> [Int64] {
        try db.integers("SELECT elapsed_seconds FROM sessions WHERE ended_at IS NULL")
    }
    func waitForTick() async throws {
        let deadline = ContinuousClock.now + .seconds(3)
        while (session.breakDuration ?? session.reading.session) < .seconds(1),
            ContinuousClock.now < deadline
        {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(await session.flush())
        let seconds = try #require(active().first)
        #expect(seconds > 0)
    }

    session.addTask("Writing")
    try await waitForTick()
    #expect(try active() == [session.reading.session.components.seconds])
    session.perform(.choose)
    session.perform(.chooseBreak)
    session.perform(.takeBreak)
    try await waitForTick()
    #expect(try active().first == session.breakDuration?.components.seconds)
    session.selectTask("Writing")
    session.perform(.pauseImmediately)
    #expect(await session.flush())
    #expect(try active().isEmpty)
    let version = try db.integers("PRAGMA data_version")
    try await Task.sleep(for: .milliseconds(1050))
    #expect(try db.integers("PRAGMA data_version") == version)
    #expect(
        try db.strings("SELECT kind FROM sessions ORDER BY id")
            == ["work", "break", "work"])
}
