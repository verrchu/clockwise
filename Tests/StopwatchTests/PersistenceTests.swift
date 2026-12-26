import Foundation
import Testing
@testable import Stopwatch

@MainActor
@Test func plannedTasksKeepTheirNamesAndOrderWithoutSelectingOne() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let names = ["Édition", "Room 'A'", "Planning 📝"]
    let initial = try TimerSession(directory: folder.directory)
    for name in names { #expect(initial.addIdleTask(name)) }
    #expect(initial.finish())

    let restored = try TimerSession(directory: folder.directory)
    #expect(restored.tasks == names)
    #expect(restored.selectedTask == nil)
    #expect(restored.timer == .ready)
    #expect(!restored.addTask(" édition "))
    #expect(try folder.database().query("SELECT count(*) FROM sessions") { $0.integer(0) } == [0])
}

@MainActor
@Test func quittingDuringWorkPreservesIndependentTotalsAndResetsOnlyTheNextSession() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    var wall = Date(timeIntervalSince1970: 90_000)
    let session = try TimerSession(directory: folder.directory, wallTime: { wall })
    let start = ContinuousClock.now
    #expect(session.addTask("Writing", at: start))
    wall.addTimeInterval(600)
    #expect(session.addTask("Reading", at: start + .seconds(600)))
    wall.addTimeInterval(-3600)
    session.selectTask("Writing", at: start + .seconds(900))
    session.checkpoint(at: start + .seconds(940))
    wall.addTimeInterval(180)
    #expect(session.finish(at: start + .seconds(1080)))

    let db = try folder.database()
    let times = try db.query("""
        SELECT started_at, ended_at, elapsed_seconds FROM sessions ORDER BY id
        """) { [$0.integer(0), $0.integer(1), $0.integer(2)] }
    #expect(times == [[90_000, 90_600, 600], [90_600, 87_000, 300], [87_000, 87_180, 180]])
    // Both rows on each side of a switch use exactly the same timestamp.
    let restored = try TimerSession(directory: folder.directory)
    #expect(restored.tasks == ["Writing", "Reading"])
    #expect(restored.selectedTask == "Writing")
    #expect(restored.timer == .paused(.init(session: .seconds(180), total: .seconds(780))))
    #expect(restored.total(for: "Reading") == .seconds(300))
    let later = start + .seconds(86_400)
    restored.perform(.start, at: later)
    #expect(restored.reading == .init(session: .zero, total: .seconds(780)))
    restored.perform(.pauseImmediately, at: later + .milliseconds(1500))
    #expect(restored.finish(at: later + .seconds(100)))
    let again = try TimerSession(directory: folder.directory)
    #expect(again.reading == .init(session: .seconds(2), total: .seconds(782)))
    #expect(again.total(for: "Reading") == .seconds(300))
}

@MainActor
@Test(arguments: [false, true])
func aBreakNeverReplacesTheLastWorkReadingOnLaunch(interrupted: Bool) throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = ContinuousClock.now
    let db: SQLite
    do {
        let session = try TimerSession(directory: folder.directory)
        db = try folder.database()
        #expect(session.addTask("Writing", at: start))
        session.perform(.choose, at: start + .seconds(2))
        session.perform(.chooseBreak, at: start + .seconds(3))
        session.perform(.setBreakMinutes(20), at: start + .seconds(4))
        session.checkpoint(at: start + .seconds(5))
        #expect(session.addIdleTask("Reading"))
        #expect(try db.query("SELECT elapsed_seconds FROM sessions") { $0.integer(0) } == [5])
        let breakStart = start + .milliseconds(10_750)
        session.perform(.takeBreak, at: breakStart)
        session.checkpoint(at: breakStart + .seconds(1205))
        if !interrupted { #expect(session.finish(at: breakStart + .milliseconds(1_206_500))) }
    }

    let restored = try TimerSession(directory: folder.directory)
    #expect(restored.tasks == ["Writing", "Reading"])
    #expect(restored.selectedTask == "Writing")
    #expect(restored.breakDuration == nil)
    #expect(restored.timer == .paused(.init(session: .seconds(11), total: .seconds(11))))
    #expect(try db.query("SELECT kind FROM sessions ORDER BY id") { try $0.text(0) } == ["work", "break"])
    let breaks = try db.query("""
        SELECT planned_seconds, elapsed_seconds FROM sessions WHERE kind='break' AND ended_at IS NOT NULL
        """) { [$0.integer(0), $0.integer(1)] }
    #expect(breaks == [[1200, interrupted ? 1205 : 1207]])
}

@MainActor
@Test func interruptedWorkUsesTheLastCheckpointOnceAndRejectsAnotherCopy() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = ContinuousClock.now
    var date = Date(timeIntervalSince1970: 0)
    do {
        let session = try TimerSession(directory: folder.directory, wallTime: { date })
        session.addTask("Writing", at: start)
        session.perform(.pauseImmediately, at: start + .seconds(600))
        session.perform(.start, at: start + .seconds(700))
        date = Date(timeIntervalSince1970: 45)
        session.checkpoint(at: start + .seconds(745))
        #expect(throws: StorageError.inUse) {
            _ = try TimerSession(directory: folder.directory)
        }
        date = Date(timeIntervalSince1970: 180)
        session.checkpoint(at: start + .seconds(880))
        let open = try folder.database().query("""
            SELECT elapsed_seconds FROM sessions WHERE ended_at IS NULL
            """) { $0.integer(0) }
        #expect(open == [180])
        // Dropping the owner without finish() leaves the last checkpoint open.
    }
    for _ in 0..<2 {
        let restored = try TimerSession(directory: folder.directory)
        #expect(restored.timer == .paused(.init(session: .seconds(180), total: .seconds(780))))
        #expect(restored.finish())
        let ends = try folder.database().query("SELECT ended_at FROM sessions ORDER BY id") {
            $0.integer(0)
        }
        #expect(ends == [0, 180])
    }
}

@MainActor
@Test func failureRollsBackASwitchAndRetryUsesTheOriginalInstant() throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = ContinuousClock.now
    var date = Date(timeIntervalSince1970: 0)
    let session = try TimerSession(directory: folder.directory, wallTime: { date })
    session.addTask("Writing", at: start)
    let db = try folder.database()
    try db.execute("""
        CREATE TRIGGER reject_start BEFORE INSERT ON sessions BEGIN
            SELECT RAISE(FAIL, 'test');
        END;
        """)
    #expect(!session.addTask("Reading", at: start + .seconds(5)))
    #expect(session.selectedTask == "Writing")
    #expect(session.timer.isRunning)
    #expect(try db.query("SELECT name FROM tasks") { try $0.text(0) } == ["Writing"])
    #expect(try db.query("SELECT count(*) FROM sessions WHERE ended_at IS NULL") {
        $0.integer(0)
    } == [1])
    date = Date(timeIntervalSince1970: 10)
    session.retrySave = {
        date.addTimeInterval(30)
        guard (try? db.execute("DROP TRIGGER reject_start")) != nil else { return false }
        return true
    }
    #expect(session.addTask("Reading", at: start + .seconds(10)))
    let times = try db.query("SELECT started_at, last_saved_at FROM sessions ORDER BY id") {
        [$0.integer(0), $0.integer(1)]
    }
    #expect(times == [[0, 10], [10, 10]])
    #expect(session.total(for: "Writing") == .seconds(10))
}

@MainActor
@Test func realTicksUpdateOneRowPerPeriodAndStopWhilePaused() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let session = try TimerSession(directory: folder.directory)
    let db = try folder.database()
    func active() throws -> [Int64] {
        try db.query("SELECT elapsed_seconds FROM sessions WHERE ended_at IS NULL") { $0.integer(0) }
    }
    func waitForTick() async throws {
        let deadline = ContinuousClock.now + .seconds(3)
        while try active() == [0] && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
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
    #expect(try active().isEmpty)
    let version = try db.query("PRAGMA data_version") { $0.integer(0) }
    try await Task.sleep(for: .milliseconds(1050))
    #expect(try db.query("PRAGMA data_version") { $0.integer(0) } == version)
    #expect(try db.query("SELECT kind FROM sessions ORDER BY id") { try $0.text(0) }
        == ["work", "break", "work"])
}
