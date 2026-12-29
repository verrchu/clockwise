import Combine
import Foundation
import GRDB
import Synchronization
import Testing

@testable import Clockwise

/// Hold the writer inside SQLite's first session update, after the row has changed but
/// before commit. Only the database thread waits on a semaphore. Both waits have deadlines.
private final class StorageGate: TransactionObserver, Sendable {
    private let entered = Mutex(false)
    private let release = DispatchSemaphore(value: 0)

    func observes(eventsOfKind kind: DatabaseEventKind) -> Bool {
        if case .update("sessions", _) = kind { return true }
        return false
    }

    func databaseDidChange(with event: DatabaseEvent) { hold() }
    func databaseDidCommit(_ db: Database) {}
    func databaseDidRollback(_ db: Database) {}

    func hold() {
        let first = entered.withLock { flag in
            defer { flag = true }
            return !flag
        }
        guard first else { return }
        #expect(!Thread.isMainThread)
        #expect(release.wait(timeout: .now() + 5) == .success)
    }

    func waitForEntry() async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !entered.withLock({ $0 }) && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(1))
        }
        try #require(entered.withLock { $0 })
    }

    func resume() { release.signal() }

    func store(in folder: TestFolder) -> SessionStore {
        var config = Configuration()
        config.prepareDatabase { db in db.add(transactionObserver: self, extent: .databaseLifetime)
        }
        return SessionStore(directory: folder.directory, configuration: config)
    }
}

@MainActor
@Test(arguments: [false, true])
func aHeldCheckpointAllowsLiveTicksSwitchAndQuit(withBreak: Bool) async throws {
    let folder = TestFolder()
    let gate = StorageGate()
    defer {
        gate.resume()
        folder.remove()
    }
    var wall = Date(timeIntervalSince1970: 0)
    // Keep scheduled ticks outside the synthetic timeline.
    let start = ContinuousClock.now + .seconds(60)
    let session = try await TimerSession(store: gate.store(in: folder), wallTime: { wall })
    let clock = WallClock()
    let first = TimerView(session: session, clock: clock)
    let second = TimerView(session: session, clock: clock)
    let menu = TaskMenuView(session: session, showMainWindow: {}, showSettings: {}, dismiss: {})
    #expect(first.session.addTask("Writing", at: start))
    #expect(menu.session.addIdleTask("Reading"))
    #expect(await session.flush())
    let db = try folder.database()
    try db.execute(
        """
        CREATE TABLE saves(session INTEGER, seconds INTEGER, closed INTEGER);
        CREATE TRIGGER record_save AFTER UPDATE ON sessions BEGIN
            INSERT INTO saves VALUES (NEW.id, NEW.elapsed_seconds, NEW.ended_at IS NOT NULL);
        END;
        """)
    wall.addTimeInterval(5)
    session.checkpoint(at: start + .seconds(5))
    try await gate.waitForEntry()
    #expect(try db.integers("SELECT elapsed_seconds FROM sessions") == [0])

    wall.addTimeInterval(2)
    for milliseconds in 6_000...7_000 {
        session.checkpoint(at: start + .milliseconds(milliseconds))
    }
    #expect(second.session.reading.session == .seconds(7))
    #expect(menu.session.total(for: "Writing") == .seconds(7))
    wall.addTimeInterval(1)
    if withBreak {
        for action in [TimerState.Action.choose, .chooseBreak, .setBreakMinutes(20), .takeBreak] {
            second.session.perform(action, at: start + .seconds(8))
        }
        #expect(first.session.timer.plannedBreakDuration == .seconds(1200))
        wall.addTimeInterval(3)
    }
    let switchAt = start + .seconds(withBreak ? 11 : 8)
    menu.session.selectTask("Reading", at: switchAt)
    session.checkpoint(at: start + .seconds(7))  // A delayed sample from the previous interval.
    #expect(first.session.selectedTask == "Reading")
    #expect(second.session.reading.session == .zero)
    #expect(second.session.total(for: "Writing") == .seconds(8))
    #expect(first.session.breakDuration == nil)
    wall.addTimeInterval(3)
    let quit = session.finish(at: switchAt + .seconds(3))
    #expect(session.finish(at: switchAt + .seconds(90)) == quit)
    #expect(!session.addIdleTask("Too late"))
    session.checkpoint(at: switchAt + .seconds(100))
    #expect(session.reading.session == .seconds(3))
    #expect(try db.integers("SELECT count(*) FROM saves") == [0])

    gate.resume()
    #expect(await quit.value)
    #expect(try db.integers("SELECT seconds FROM saves WHERE NOT closed ORDER BY rowid") == [5, 7])
    let closures = try db.integers("SELECT session FROM saves WHERE closed ORDER BY rowid")
    #expect(closures == (withBreak ? [1, 2, 3] : [1, 2]))
    let rows = try db.strings(
        """
        SELECT printf('%s %s %d %d %d %d', name, kind, started_at, ended_at, elapsed_seconds,
                      planned_seconds)
        FROM sessions JOIN tasks ON tasks.id = task_id ORDER BY sessions.id
        """)
    #expect(
        rows
            == (withBreak
                ? ["Writing work 0 8 8 0", "Writing break 8 11 3 1200", "Reading work 11 14 3 0"]
                : ["Writing work 0 8 8 0", "Reading work 8 11 3 0"]))
    let reopened = try await TimerSession(directory: folder.directory)
    #expect(reopened.total(for: "Writing") == .seconds(8))
    #expect(reopened.timer == .paused(.init(session: .seconds(3), total: .seconds(3))))
}

@MainActor
@Test(arguments: [false, true])
func quitShowsTheFinalWorkReadingWhileAWriteIsHeld(duringBreak: Bool) async throws {
    let folder = TestFolder()
    let gate = StorageGate()
    defer {
        gate.resume()
        folder.remove()
    }
    var samples = 0
    let session = try await TimerSession(
        store: gate.store(in: folder),
        wallTime: {
            samples += 1
            return Date(timeIntervalSince1970: Double(samples))
        })
    let start = ContinuousClock.now + .seconds(60)
    #expect(session.addTask("Writing", at: start))
    session.checkpoint(at: start + .seconds(1))
    try await gate.waitForEntry()
    #expect(session.addTask("Reading", at: start + .seconds(3)))
    session.selectTask("Writing", at: start + .seconds(5))
    let workEnd = start + .milliseconds(6500)
    if duringBreak {
        for action in [TimerState.Action.choose, .chooseBreak, .takeBreak] {
            session.perform(action, at: workEnd)
        }
        #expect(session.breakDuration == .zero)
    }

    let finalSample = samples + 1
    let quit = session.finish(at: duringBreak ? workEnd + .milliseconds(1500) : workEnd)
    #expect(session.finish(at: start + .seconds(90)) == quit)
    #expect(samples == finalSample)
    let pending = session.reading
    #expect(session.timer == .paused(.init(session: .seconds(2), total: .seconds(5))))
    #expect(session.total(for: "Writing") == .seconds(5))
    #expect(session.breakDuration == nil)

    gate.resume()
    #expect(await quit.value)
    let reopened = try await TimerSession(directory: folder.directory)
    #expect(reopened.reading == pending)
    #expect(reopened.total(for: "Writing") == pending.total)
    #expect(reopened.total(for: "Reading") == .seconds(2))
    let db = try folder.database()
    #expect(
        try db.integers("SELECT ended_at FROM sessions ORDER BY id DESC LIMIT 1")
            == [Int64(finalSample)])
    let breaks = try db.integers("SELECT elapsed_seconds FROM sessions WHERE kind = 'break'")
    #expect(breaks == (duringBreak ? [2] : []))
}

@MainActor
@Test func aFullQueuePausesInputUntilSpaceReturnsAndPreservesAcceptedTasks() async throws {
    let folder = TestFolder()
    let gate = StorageGate()
    defer {
        gate.resume()
        folder.remove()
    }
    let start = ContinuousClock.now + .seconds(60)
    let session = try await TimerSession(store: gate.store(in: folder))
    #expect(session.addTask("Writing", at: start))
    session.checkpoint(at: start + .seconds(1))
    try await gate.waitForEntry()
    for number in 1...100 where session.acceptsChanges {
        #expect(session.addIdleTask("Plan \(number)"))
    }
    #expect(!session.acceptsChanges)
    #expect(!session.addIdleTask("Deferred"))
    session.checkpoint(at: start + .seconds(2))
    #expect(session.reading.total == .seconds(2))
    gate.resume()
    #expect(await session.flush())
    #expect(session.acceptsChanges)
    #expect(session.addIdleTask("Deferred"))
    #expect(await session.finish(at: start + .seconds(3)).value)
    let saved = try await folder.restore()
    #expect(saved.names == session.tasks)
    #expect(saved.lastSession == .seconds(3))
}

@MainActor
@Test(arguments: [5, 11], [false, true])
func failedCheckpointOrFinalSaveDuringQuit(failedAt: Int, retry: Bool) async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = ContinuousClock.now + .seconds(60)
    var wall = Date(timeIntervalSince1970: 0)
    let session = try await TimerSession(directory: folder.directory, wallTime: { wall })
    #expect(session.addTask("Writing", at: start))
    #expect(await session.flush())
    let db = try folder.database()
    try db.execute(
        """
        CREATE TRIGGER reject_save BEFORE UPDATE ON sessions WHEN NEW.last_saved_at = \(failedAt)
        BEGIN SELECT RAISE(FAIL, 'test'); END;
        """)
    var alerts = 0
    session.retrySave = { [weak session] in
        alerts += 1
        wall.addTimeInterval(300)
        #expect(session?.acceptsChanges == false)
        #expect(
            (try? db.integers("SELECT last_saved_at FROM sessions WHERE ended_at IS NULL"))
                == [failedAt == 5 ? 0 : 8])
        return retry && (try? db.execute("DROP TRIGGER reject_save")) != nil
    }
    wall.addTimeInterval(5)
    session.checkpoint(at: start + .seconds(5))
    wall.addTimeInterval(3)
    #expect(session.addTask("Reading", at: start + .seconds(8)))
    wall.addTimeInterval(3)
    let quit = session.finish(at: start + .seconds(11))
    #expect(await quit.value == retry)
    #expect(alerts == 1)
    let saved = try await folder.restore()
    if retry {
        #expect(saved.totals == ["Writing": .seconds(8), "Reading": .seconds(3)])
        #expect(try db.integers("SELECT ended_at FROM sessions ORDER BY id") == [8, 11])
    } else if failedAt == 5 {
        #expect(saved.totals == ["Writing": .zero])
    } else {
        #expect(saved.totals == ["Writing": .seconds(8), "Reading": .zero])
    }
}

@Test func cancellingAnInFlightSwitchRollsBackAndKeepsTheOriginalRow() async throws {
    let folder = TestFolder()
    let gate = StorageGate()
    defer {
        gate.resume()
        folder.remove()
    }
    let store = gate.store(in: folder)
    _ = try await store.restore()
    let start = ContinuousClock.now
    let first = SessionInterval(task: "Writing", since: start, plannedSeconds: nil)
    let second = SessionInterval(task: "Reading", since: start + .seconds(3), plannedSeconds: nil)
    try await store.apply(
        .transition(from: nil, to: first, creatingTask: true, at: start, date: .now))
    let change = SessionEvent.transition(
        from: first, to: second, creatingTask: true,
        at: second.since, date: .now)
    let task = Task { try await store.apply(change) }
    try await gate.waitForEntry()
    task.cancel()
    gate.resume()
    await #expect(throws: CancellationError.self) { try await task.value }
    let db = try folder.database()
    #expect(try db.integers("SELECT id FROM sessions WHERE ended_at IS NULL") == [1])
    #expect(try db.strings("SELECT name FROM tasks") == ["Writing"])
    try await store.apply(change)
    await #expect(throws: StorageError.damaged) {
        try await store.apply(.checkpoint(first, at: start + .seconds(30), date: .now))
    }
    #expect(try db.integers("SELECT elapsed_seconds FROM sessions ORDER BY id") == [3, 0])
    await store.close()
}

@MainActor
@Test func workHistoryChangesArriveAfterCommitEvenWhenTheViewOpensDuringASwitch() async throws {
    let folder = TestFolder()
    let gate = StorageGate()
    defer {
        gate.resume()
        folder.remove()
    }
    let start = ContinuousClock.now + .seconds(60)
    let midnight = Date(timeIntervalSince1970: 0)
    var wall = midnight
    let session = try await TimerSession(store: gate.store(in: folder), wallTime: { wall })
    #expect(session.addTask("Writing", at: start))
    #expect(await session.flush())
    wall.addTimeInterval(10)
    #expect(session.addTask("Reading", at: start + .seconds(10)))
    try await gate.waitForEntry()

    var changes: [Int] = []
    let token = session.workHistoryChanges.sink { changes.append($0) }
    defer { token.cancel() }
    let range = midnight..<midnight.addingTimeInterval(60)
    let navigation = CalendarNavigation(date: midnight)
    let source = CalendarHistorySource(navigation: navigation, session: session, now: { wall })
    source.setVisible(true)
    let stale = try #require(source.pending)
    await Task.yield()
    navigation.step(1)
    let away = try #require(source.pending)
    navigation.step(-1)
    #expect(stale.isCancelled && away.isCancelled)
    let obsolete = Task { try await session.workHistory(in: range) }
    await Task.yield()
    obsolete.cancel()
    wall.addTimeInterval(5)
    session.perform(.pauseImmediately, at: start + .seconds(15))
    #expect(changes == [1])
    gate.resume()
    await #expect(throws: CancellationError.self) { try await obsolete.value }
    #expect(await session.flush())
    #expect(changes == [1, 2, 3])
    await source.pending?.value
    #expect(!source.failed && !source.history.hasLiveSession)
    let saved = try await session.workHistory(in: range)
    try #require(saved.map(\.name) == ["Writing", "Reading"])
    #expect(source.history.sessions(on: midnight) == saved)
    source.setVisible(false)
    #expect(saved.last?.end == wall)
    let boundary = midnight.addingTimeInterval(10)
    #expect(try await session.workHistory(in: midnight..<boundary) == [saved[0]])
    #expect(try await session.workHistory(in: boundary..<wall) == [saved[1]])
    #expect(await session.finish().value)
}

@MainActor
@Test func slowOpeningLeavesTheMainActorFreeUntilCrashRecoveryCompletes() async throws {
    let folder = TestFolder()
    let gate = StorageGate()
    defer {
        gate.resume()
        folder.remove()
    }
    _ = try await folder.restore()
    let db = try folder.database()
    try db.execute(
        """
        INSERT INTO tasks(name, creation_order) VALUES ('Writing', 0);
        INSERT INTO sessions(task_id, kind, started_at, last_saved_at, elapsed_seconds)
        VALUES (1, 'work', 0, 7, 7);
        """)
    var config = Configuration()
    config.prepareDatabase { _ in gate.hold() }
    let store = SessionStore(directory: folder.directory, configuration: config)
    let launch = Task { try await TimerSession(store: store) }
    try await gate.waitForEntry()
    #expect(try db.integers("SELECT id FROM sessions WHERE ended_at IS NULL") == [1])
    gate.resume()
    let session = try await launch.value
    #expect(try db.integers("SELECT ended_at FROM sessions") == [7])
    #expect(session.timer == .paused(.init(session: .seconds(7), total: .seconds(7))))
    let start = Date(timeIntervalSince1970: 0)
    let history = try await session.workHistory(in: start..<start.addingTimeInterval(60))
    #expect(history.count == 1)
    #expect(history.first?.end == start.addingTimeInterval(7))
    #expect(await session.finish().value)
}

@MainActor
@Test func discardingAnUnsaveableSwitchAbandonsAllLaterEvents() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let session = try await TimerSession(directory: folder.directory)
    let start = ContinuousClock.now + .seconds(60)
    #expect(session.addTask("Writing", at: start))
    session.checkpoint(at: start + .seconds(2))
    #expect(await session.flush())
    let db = try folder.database()
    try db.execute(
        """
        CREATE TRIGGER reject_start BEFORE INSERT ON sessions BEGIN
            SELECT RAISE(FAIL, 'test');
        END;
        """)
    var alerts = 0
    session.retrySave = {
        alerts += 1
        return false
    }
    #expect(session.addTask("Reading", at: start + .seconds(5)))
    #expect(session.addIdleTask("Planning"))
    session.checkpoint(at: start + .seconds(8))
    #expect(await !session.flush())
    #expect(!session.acceptsChanges)
    #expect(await !session.finish().value)
    #expect(alerts == 1)
    let reopened = try await folder.restore()
    #expect(reopened.totals == ["Writing": .seconds(2)])
}

@Test func aCheckpointCannotUpdateAnotherOpenRow() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let store = SessionStore(directory: folder.directory)
    _ = try await store.restore()
    let start = ContinuousClock.now
    let work = SessionInterval(task: "Writing", since: start, plannedSeconds: nil)
    try await store.apply(
        .transition(from: nil, to: work, creatingTask: true, at: start, date: .now))
    let db = try folder.database()
    try db.execute(
        """
        UPDATE sessions SET ended_at = last_saved_at;
        INSERT INTO sessions(task_id, kind, started_at, last_saved_at) VALUES (1, 'work', 1, 1);
        """)
    await #expect(throws: StorageError.damaged) {
        try await store.apply(.checkpoint(work, at: start + .seconds(60), date: .now))
    }
    #expect(try db.integers("SELECT elapsed_seconds FROM sessions ORDER BY id") == [0, 0])
    await store.close()
}
