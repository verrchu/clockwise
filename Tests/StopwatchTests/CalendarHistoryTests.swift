import SwiftUI
import Testing

@testable import Stopwatch

private let midnight = Date(timeIntervalSince1970: 0)
private let utc: Calendar = {
    var value = Calendar(identifier: .gregorian)
    value.timeZone = .gmt
    return value
}()

private func work(
    _ id: Int64, task: Int64 = 1, from start: Double, to end: Double?, seconds: Int64? = nil
) -> WorkSession {
    WorkSession(
        id: id, taskID: task, name: "Writing", start: midnight.addingTimeInterval(start),
        end: end.map(midnight.addingTimeInterval), elapsedSeconds: seconds)
}

@Test func calendarHistoryIndexesOvernightSessionsAndSharesTaskColors() throws {
    let before = work(1, from: -300, to: 0, seconds: 300)
    let during = work(2, task: 2, from: -7, to: 7, seconds: 13)
    let after = work(3, from: 0, to: 60, seconds: 60)
    let simultaneous = work(4, task: 10, from: 0, to: 45, seconds: 45)
    let rows = [simultaneous, after, before, during]
    let now = midnight.addingTimeInterval(60)
    let history = CalendarHistory(sessions: rows, calendar: utc, now: now)
    let previous = midnight.addingTimeInterval(-1)
    #expect(history.sessions(on: previous) == [before, during])
    #expect(history.sessions(on: now) == [during, after, simultaneous])
    #expect(!history.hasLiveSession)
    #expect(before.taskColor == after.taskColor)
    #expect(before.taskColor == simultaneous.taskColor)
    #expect(before.taskColor != during.taskColor)
    #expect(during.elapsedSeconds(on: previous, calendar: utc, at: now) == 7)
    #expect(during.elapsedSeconds(on: now, calendar: utc, at: now) == 6)
    #expect(before.elapsedSeconds(on: now, calendar: utc, at: now) == 0)
    var western = utc
    western.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let shifted = CalendarHistory(sessions: rows, calendar: western, now: now)
    #expect(shifted.sessions(on: previous) == [before, during, after, simultaneous])
    #expect(during.elapsedSeconds(on: now, calendar: western, at: now) == 13)
}

@Test func calendarHistoryIndexesLiveWorkAtMidnightOnlyInsideTheRequestedRange() {
    let live = work(1, from: -300, to: nil)
    let previous = midnight.addingTimeInterval(-3600)
    let day = midnight..<midnight.addingTimeInterval(86400)
    let yesterday = CalendarHistory(
        sessions: [live], calendar: utc, now: midnight, limitedTo: previous..<midnight)
    #expect(!yesterday.hasLiveSession)
    #expect(yesterday.sessions(on: midnight).isEmpty)
    #expect(yesterday.sessions(on: previous) == [live])
    let today = CalendarHistory(sessions: [live], calendar: utc, now: midnight, limitedTo: day)
    #expect(today.hasLiveSession)
    #expect(today.sessions(on: midnight) == [live])
    #expect(today.sessions(on: previous).isEmpty)
    #expect(today.sessions(on: day.upperBound).isEmpty)
    #expect(
        live.elapsedSeconds(on: midnight, calendar: utc, at: midnight.addingTimeInterval(3)) == 3)
    let fresh = work(2, from: 0, to: nil)
    #expect(CalendarHistory(sessions: [fresh], calendar: utc, now: midnight).hasLiveSession)
}

@Test func calendarHistoryKeepsMeasuredTimeWhenTheWallClockChanges() {
    let reversed = work(1, from: 0, to: -100, seconds: 30)
    #expect(reversed.end == midnight.addingTimeInterval(-100))
    #expect(reversed.finish(at: midnight) == midnight.addingTimeInterval(30))
    #expect(reversed.elapsedSeconds(on: midnight, calendar: utc, at: midnight) == 30)
    var live = work(2, from: 0, to: nil)
    let since = ContinuousClock.now - .seconds(45)
    live.liveSince = since
    let now = midnight.addingTimeInterval(900)
    let reading = live.elapsedSeconds(at: now)
    #expect((45...since.duration(to: .now).components.seconds).contains(reading))
}

@Test func calendarHistorySharesRoundedBoundariesAcrossTimelineFragments() {
    let session = work(1, from: 0, to: 45, seconds: 44)
    let edges = [0.0, 15, 30, 45].map(midnight.addingTimeInterval)
    let fragments = zip(edges, edges.dropFirst()).map { from, to in
        session.elapsedSeconds(in: from..<to, at: midnight)
    }
    #expect(fragments == [15, 14, 15])
    #expect(fragments.reduce(0, +) == session.elapsedSeconds(at: midnight))
}

@Test func calendarHistoryBoundsQueriesToLocalDaysAndNeighboringOverviewPages() throws {
    func query(_ mode: CalendarMode, calendar: Calendar = utc) throws -> CalendarHistoryRequest {
        try #require(
            CalendarHistoryRequest(
                date: midnight, mode: mode, calendar: calendar, now: midnight, revision: 1))
    }
    let day = try query(.day)
    #expect(day.range == midnight..<midnight.addingTimeInterval(86400))
    let week = try query(.week)
    #expect(week.range.contains(midnight))
    #expect(week.range.upperBound.timeIntervalSince(week.range.lowerBound) == 7 * 86400)
    for mode in [CalendarMode.month, .year] {
        let padded = try query(mode)
        #expect(padded.range.lowerBound == utc.date(byAdding: mode.unit, value: -1, to: midnight))
        #expect(padded.range.upperBound == utc.date(byAdding: mode.unit, value: 2, to: midnight))
    }
    var western = utc
    western.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let shifted = try query(.day, calendar: western)
    #expect(shifted.today != day.today)
    #expect(shifted.range.upperBound == midnight.addingTimeInterval(8 * 3600))
}

@MainActor
@Test func calendarHistoryFollowsMenuActionsAndRetriesFailedReads() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    var wall = midnight
    let session = try await TimerSession(directory: folder.directory, wallTime: { wall })
    let menu = TaskMenuView(session: session, showMainWindow: {}, showSettings: {}, dismiss: {})
    let navigation = CalendarNavigation(date: wall, calendar: utc)
    let source = CalendarHistorySource(navigation: navigation, session: session, now: { wall })
    source.setVisible(true)
    let first = try #require(source.pending)
    #expect(session.addIdleTask("Writing"))
    #expect(await session.flush())
    #expect(source.pending == first)
    menu.select("Writing")
    #expect(await session.flush())
    await source.pending?.value
    #expect(source.history.hasLiveSession)
    source.setVisible(false)
    #expect(!source.history.hasLiveSession)
    wall.addTimeInterval(240)
    menu.select("Writing", pause: true)
    #expect(await session.flush())
    #expect(source.pending == nil)
    source.setVisible(true)
    await source.pending?.value
    #expect(source.history.sessions(on: wall).first?.end == wall)

    try FileManager.default.setAttributes(
        [.posixPermissions: 0o400], ofItemAtPath: folder.file.path)
    navigation.mode = .month
    await source.pending?.value
    #expect(source.failed)
    #expect(source.history.sessions(on: wall).isEmpty)
    try FileManager.default.setAttributes(
        [.posixPermissions: 0o600], ofItemAtPath: folder.file.path)
    source.retry()
    await source.pending?.value
    #expect(!source.failed)
    #expect(source.history.sessions(on: wall).first?.end == wall)
    let retry = source.pending
    navigation.show(wall.addingTimeInterval(86400), in: .month)
    #expect(source.pending == retry)
    source.setVisible(false)
    #expect(await session.finish().value)
}

@MainActor
@Test func calendarHistoryRefreshesAtLocalMidnightWithoutPollingCheckpoints() async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    var wall = midnight.addingTimeInterval(-5)
    let session = try await TimerSession(directory: folder.directory, wallTime: { wall })
    let navigation = CalendarNavigation(date: midnight, calendar: utc)
    navigation.mode = .day
    let source = CalendarHistorySource(navigation: navigation, session: session, now: { wall })
    let start = ContinuousClock.now + .seconds(60)
    #expect(session.addTask("Writing", at: start))
    #expect(await session.flush())
    source.setVisible(true)
    let first = try #require(source.pending)
    await first.value
    #expect(source.history.sessions(on: midnight).isEmpty)
    for seconds in 1...4 {
        wall.addTimeInterval(1)
        session.checkpoint(at: start + .seconds(seconds))
        #expect(await session.flush())
        source.refreshCalendar()
        #expect(source.pending == first)
    }
    wall = midnight
    source.refreshCalendar()
    await source.pending?.value
    #expect(source.history.hasLiveSession)
    #expect(source.history.sessions(on: midnight).map(\.name) == ["Writing"])
    source.setVisible(false)
    #expect(await session.finish(at: start + .seconds(5)).value)
}

@MainActor
@Test(arguments: [false, true], [false, true])
func calendarHistoryKeepsLiveWorkAcrossClockRollback(
    reopen: Bool, acrossMidnight: Bool
) async throws {
    let folder = TestFolder()
    defer { folder.remove() }
    let start = midnight.addingTimeInterval(acrossMidnight ? 0 : 36000)
    var wall = start
    let session = try await TimerSession(directory: folder.directory, wallTime: { wall })
    let since = ContinuousClock.now - .seconds(45)
    #expect(session.addTask("Writing", at: since))
    #expect(await session.flush())
    let navigation = CalendarNavigation(date: wall, calendar: utc)
    navigation.mode = acrossMidnight ? .week : .day
    let source = CalendarHistorySource(navigation: navigation, session: session, now: { wall })
    source.setVisible(true)
    await source.pending?.value
    let initial = try #require(source.history.sessions(on: wall).first)
    #expect(initial.start == start)

    if reopen { source.setVisible(false) }
    wall = start.addingTimeInterval(-1)
    if reopen { source.setVisible(true) } else { source.refreshCalendar() }
    let read = try #require(source.pending)
    await read.value
    let projected = try #require(source.history.sessions(on: wall).first)
    #expect(source.history.hasLiveSession)
    #expect(projected.id == initial.id)
    #expect(projected.originalStart == start)
    #expect(projected.interval(on: wall, calendar: utc, at: wall)?.upperBound == wall)
    #expect(projected.liveSince == since)
    let day = try #require(utc.dateInterval(of: .day, for: wall))
    let stored = try await session.workHistory(in: day.start..<day.end)
    #expect(stored == [initial])
    if acrossMidnight {
        #expect(source.history.sessions(on: start).isEmpty)
        #expect(try await session.workHistory(in: start..<start.addingTimeInterval(60)).isEmpty)
    }

    wall = start.addingTimeInterval(1)
    source.refreshCalendar()
    await source.pending?.value
    if !acrossMidnight { #expect(source.pending == read) }
    let current = source.history.sessions(on: wall)
    #expect(current.map(\.id) == [initial.id])
    #expect(source.history.hasLiveSession)
    let active = try #require(current.first)
    #expect(active.interval(on: wall, calendar: utc, at: wall)?.upperBound == wall)
    let reading = active.elapsedSeconds(at: wall)
    #expect((45...since.duration(to: .now).components.seconds).contains(reading))
    source.setVisible(false)
    #expect(await session.finish().value)
}
