import Combine
import Foundation
import GRDB
import Testing

@testable import Clockwise

@MainActor
@Test func workHistoryReplaysTransitionsAndGrowsOneLiveSessionBetweenCommits() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let morning = Date(timeIntervalSince1970: 9 * 3600)
    var wall = morning
    let period = morning..<morning.addingTimeInterval(3600)
    let session = try await TimerSession(directory: folder.directory, wallTime: { wall })
    let start = ContinuousClock.now + .seconds(60)
    var changes: [Int] = []
    let token = session.workHistoryChanges.sink { changes.append($0) }
    defer { token.cancel() }
    #expect(try await session.workHistory(in: period).isEmpty)

    #expect(session.addTask("Writing", at: start))
    #expect(session.addIdleTask("Reading"))
    #expect(await session.flush())
    let live = try #require(try await session.workHistory(in: period).first)
    #expect(live.name == "Writing" && live.start == morning && live.end == nil)
    #expect(live.elapsedSeconds == nil)
    #expect(live.liveSince == start)
    #expect(try await session.workHistory(in: morning.addingTimeInterval(-60)..<morning).isEmpty)
    let future = morning.addingTimeInterval(3600)..<morning.addingTimeInterval(7200)
    #expect(try await session.workHistory(in: future).isEmpty)

    var late: [Int] = []
    let second = session.workHistoryChanges.sink { late.append($0) }
    defer { second.cancel() }
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    for seconds in 1...3 {
        wall.addTimeInterval(1)
        session.checkpoint(at: start + .seconds(seconds))
        #expect(await session.flush())
        #expect(try await session.workHistory(in: period) == [live])
        #expect(live.interval(on: morning, calendar: utc, at: wall) == morning..<wall)
    }
    #expect(changes == [0, 1])
    #expect(late == [1])

    wall = morning.addingTimeInterval(600)
    session.selectTask("Reading", at: start + .seconds(600))
    wall = morning.addingTimeInterval(900)
    session.selectTask("Writing", at: start + .seconds(900))
    #expect(await session.flush())
    var rows = try await session.workHistory(in: period)
    try #require(rows.map(\.name) == ["Writing", "Reading", "Writing"])
    #expect(rows.map(\.id) == [live.id, live.id + 1, live.id + 2])
    #expect(rows.map(\.taskID) == [live.taskID, live.taskID + 1, live.taskID])
    #expect(rows[0].end == rows[1].start && rows[1].end == rows[2].start)
    #expect(rows[2].end == nil)
    #expect(rows.compactMap(\.liveSince) == [start + .seconds(900)])
    for action in [TimerState.Action.choose, .chooseBreak, .setBreakMinutes(20)] {
        session.perform(action, at: start + .seconds(910))
    }
    #expect(changes == [0, 1, 2, 3])
    wall = morning.addingTimeInterval(1080)
    session.perform(.takeBreak, at: start + .seconds(1080))
    #expect(await session.flush())
    #expect(late == [1, 2, 3, 4])
    rows = try await session.workHistory(in: period)
    #expect(rows.compactMap { row in row.end?.timeIntervalSince(row.start) } == [600, 300, 180])
    #expect(rows.compactMap(\.elapsedSeconds) == [600, 300, 180])
    #expect(try await session.workHistory(in: wall..<period.upperBound).isEmpty)

    wall.addTimeInterval(60)
    #expect(await session.finish(at: start + .seconds(1140)).value)
    let reopened = try await TimerSession(directory: folder.directory)
    #expect(try await reopened.workHistory(in: period) == rows)
    #expect(await reopened.finish().value)
}

@Test func workHistoryReadsOverlapsInStableOrderWithoutChangingTheStore() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let store = SessionStore(directory: folder.directory)
    _ = try await store.restore()
    try await store.apply(.addTask("Writing"))
    try await store.apply(.addTask("Édition"))
    let db = try folder.database()
    try db.execute(
        """
        INSERT INTO sessions(task_id, kind, started_at, ended_at, last_saved_at, elapsed_seconds)
        VALUES (1, 'work', 0, 10, 10, 10),
               (1, 'work', 10, 40, 40, 30),
               (2, 'work', 10, 14, 14, 3),
               (1, 'work', 11, 12, 12, 1),
               (2, 'work', 14, 16, 16, 2),
               (1, 'work', 19.75, 19.875, 19.875, 0),
               (2, 'work', 20, 30, 30, 10),
               (1, 'work', 30, 29, 29, 5),
               (1, 'work', 35, 35, 35, 0);
        """)
    let version = try db.integers("PRAGMA data_version")
    func history(_ from: Double, _ to: Double) async throws -> [WorkSession] {
        let lower = Date(timeIntervalSince1970: from)
        let upper = Date(timeIntervalSince1970: to)
        return try await store.workHistory(in: lower..<upper, at: upper)
    }
    let rows = try await history(10, 20)
    #expect(rows.map(\.id) == [2, 3, 4, 5, 6])
    #expect(rows.map(\.name) == ["Writing", "Édition", "Writing", "Édition", "Writing"])
    #expect(rows.compactMap(\.elapsedSeconds) == [30, 3, 1, 2, 0])
    #expect(try await history(14, 19.75).map(\.id) == [2, 5])
    #expect(try await history(10, 10).isEmpty)
    let reversed = try await history(34, 35)
    #expect(reversed.map(\.id) == [2, 8])
    #expect(reversed.last?.end == Date(timeIntervalSince1970: 29))
    #expect(try await history(35, 40).map(\.id) == [2])
    #expect(try await history(40, 45).isEmpty)
    #expect(try db.integers("PRAGMA data_version") == version)
    await store.close()
}

@Test(arguments: [(3, 8, 23), (11, 1, 25)])
func workHistorySlicesAtLocalMidnightAcrossTimeChanges(month: Int, day: Int, hours: Int)
    async throws
{
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let date = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
    let midnight = date.addingTimeInterval(Double(hours) * 3600)
    let previous = date.addingTimeInterval(-900)
    let now = midnight.addingTimeInterval(90)
    let folder = TestFolder()
    defer { folder.remove() }
    let store = SessionStore(directory: folder.directory)
    _ = try await store.restore()
    try await store.apply(.addTask("Writing"))
    let db = try folder.database()
    try await db.write { db in
        try db.execute(
            sql: """
                INSERT INTO sessions(task_id, kind, started_at, ended_at, last_saved_at, elapsed_seconds)
                VALUES (1, 'work', :date, :midnight, :midnight, :seconds),
                       (1, 'work', :previous, :midnight, :midnight, :seconds + 900),
                       (1, 'work', :midnight, :now, :now, 90),
                       (1, 'work', :date, NULL, :midnight, :seconds);
                """,
            arguments: [
                "previous": previous.timeIntervalSince1970, "date": date.timeIntervalSince1970,
                "midnight": midnight.timeIntervalSince1970, "now": now.timeIntervalSince1970,
                "seconds": hours * 3600,
            ])
    }
    let rows = try await store.workHistory(in: date..<midnight, at: now)
    #expect(rows.map(\.id) == [2, 1, 4])
    let finished = try #require(rows.first)
    let open = try #require(rows.last)
    #expect(try await store.workHistory(in: previous..<date, at: now) == [finished])
    #expect(try await store.workHistory(in: midnight..<now, at: now).map(\.id) == [4, 3])
    #expect(finished.interval(on: previous, calendar: calendar, at: midnight) == previous..<date)
    #expect(finished.interval(on: date, calendar: calendar, at: midnight) == date..<midnight)
    #expect(finished.interval(on: midnight, calendar: calendar, at: midnight) == nil)
    #expect(open.interval(on: date, calendar: calendar, at: now) == date..<midnight)
    #expect(open.interval(on: midnight, calendar: calendar, at: now) == midnight..<now)
    await store.close()
}
