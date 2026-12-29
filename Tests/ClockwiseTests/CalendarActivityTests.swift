import Foundation
import Testing

@testable import Clockwise

private struct ActivityFixture {
    let calendar: Calendar
    let day: Date

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Kathmandu"))
        self.calendar = calendar
        day = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
    }

    // Offsets are seconds from local midnight, including the previous calendar year.
    func row(_ id: Int64, task: Int64, from: Int64, to: Int64? = nil, saved: Int64? = nil)
        -> WorkSession
    {
        WorkSession(
            id: id, taskID: task, name: "Task \(task)",
            start: day.addingTimeInterval(Double(from)),
            end: to.map { day.addingTimeInterval(Double($0)) },
            elapsedSeconds: saved ?? to.map { $0 - from })
    }

    func activity(_ rows: [WorkSession], now: TimeInterval, previous: Bool = false)
        -> CalendarActivity
    {
        let clock = day.addingTimeInterval(now)
        let date = previous ? day.addingTimeInterval(-1) : day
        let history = CalendarHistory(sessions: rows, calendar: calendar, now: clock)
        return CalendarActivity(
            day: date, calendar: calendar, now: clock,
            sessions: history.sessions(on: date))
    }
}

@Test func monthUsesSavedSecondsGroupsRepeatedTasksAndPinsTheLiveOneFirst() throws {
    let f = try ActivityFixture()
    let work = f.activity(
        [
            f.row(1, task: 3, from: 0, to: 1500, saved: 1501),
            f.row(2, task: 2, from: 1500, to: 2100),
            f.row(3, task: 3, from: 2100, to: 4500),
            f.row(4, task: 1, from: 4500, to: 5100),
            f.row(5, task: 4, from: 5100, to: 5110),
            f.row(6, task: 4, from: 5200),
        ], now: 5210)
    let tasks = work.tasks
    #expect(tasks.map(\.id) == [4, 3, 1, 2])
    #expect(tasks.map(\.seconds) == [20, 3901, 600, 600])
    #expect(tasks.map(\.duration) == ["<1m", "1:05", "10m", "10m"])
    #expect(tasks.map(\.live) == [true, false, false, false])
}

@Test func yearCountsEachOccupiedMomentOnceAndLeavesGapsUnshaded() throws {
    let f = try ActivityFixture()
    let rows = [
        f.row(1, task: 1, from: 500, to: 1200),
        f.row(2, task: 2, from: 0, to: 600),
        f.row(3, task: 3, from: 0, to: 180),
        f.row(4, task: 4, from: 100, to: 200),
        f.row(5, task: 5, from: 1200, to: 1500),
        f.row(6, task: 2, from: 1800),
    ]
    #expect(f.activity(rows, now: 1860).occupiedSeconds == 1560)
    #expect(f.activity(rows, now: 1920).occupiedSeconds == 1620)
    #expect(CalendarActivity.shade(1, live: false) > 0)
    #expect(CalendarActivity.shade(1, live: false) < CalendarActivity.shade(3600, live: false))
    #expect(
        CalendarActivity.shade(21600, live: false) == CalendarActivity.shade(86400, live: false))
}

@Test func calendarActivityClipsAtLocalMidnightAndOnlyMarksTodayLive() throws {
    let f = try ActivityFixture()
    let rows = [
        f.row(1, task: 1, from: -600, to: 0),
        f.row(2, task: 2, from: -200, to: 100),
        f.row(3, task: 3, from: -100),
    ]
    let yesterday = f.activity(rows, now: 300, previous: true)
    #expect(yesterday.tasks.map(\.seconds) == [600, 200, 100])
    #expect(yesterday.occupiedSeconds == 600)
    #expect(!yesterday.hasLiveWork)
    #expect(yesterday.tasks.allSatisfy { !$0.live })
    let today = f.activity(rows, now: 300)
    #expect(today.tasks.map(\.id) == [3, 2])
    #expect(today.tasks.map(\.seconds) == [300, 100])
    #expect(today.occupiedSeconds == 300)
    #expect(today.hasLiveWork)
}

@Test func calendarActivityShowsNewLiveWorkBeforeTheFirstMinuteTick() throws {
    let f = try ActivityFixture()
    let empty = f.activity([], now: 0)
    #expect(empty.tasks.isEmpty)
    #expect(CalendarActivity.shade(empty.occupiedSeconds, live: empty.hasLiveWork) == 0)
    let started = f.activity([f.row(1, task: 1, from: 0)], now: 0)
    #expect(started.tasks.first?.live == true)
    #expect(started.occupiedSeconds == 0)
    #expect(CalendarActivity.shade(started.occupiedSeconds, live: started.hasLiveWork) > 0)
    #expect(CalendarActivity.summary(0, live: true).contains("Live"))
}

@Test(arguments: [(3, 14, 23), (11, 7, 25)])
func calendarActivityUsesTheFullLocalDayAcrossClockChanges(
    month: Int, day: Int, hours: Int
) throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let start = try #require(
        calendar.date(from: DateComponents(year: 2027, month: month, day: day)))
    let next = try #require(calendar.date(byAdding: .day, value: 1, to: start))
    let work = WorkSession(
        id: 1, taskID: 1, name: "Writing",
        start: start.addingTimeInterval(-3600), end: next.addingTimeInterval(3600),
        elapsedSeconds: Int64((hours + 2) * 3600))
    let activity = CalendarActivity(
        day: start, calendar: calendar, now: next, sessions: [work])
    #expect(activity.occupiedSeconds == Double(hours * 3600))
    #expect(activity.tasks.first?.seconds == Int64(hours * 3600))
}

@Test(arguments: [false, true])
func yearShowsOnlyCompleteMinutesWithoutRoundingTheShading(live: Bool) {
    func summary(_ seconds: TimeInterval) -> String {
        CalendarActivity.summary(seconds, live: live)
    }

    #expect(summary(0.5).hasPrefix("<1m"))
    #expect(summary(59.99) == summary(0.5))
    #expect(summary(60) != summary(59.99))
    #expect(summary(90) == summary(60))
    #expect(summary(90) != summary(120))
    #expect(summary(3599) == summary(3540))
    #expect(summary(3600) != summary(3599))
    #expect(CalendarActivity.shade(90, live: live) > CalendarActivity.shade(60, live: live))
}
