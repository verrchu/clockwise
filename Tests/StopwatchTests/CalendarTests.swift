import Foundation
import Testing

@testable import Stopwatch

private func gregorian(_ zone: String = "UTC", firstWeekday: Int = 2) throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    calendar.firstWeekday = firstWeekday
    return calendar
}

extension Calendar {
    fileprivate func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(date(from: DateComponents(year: year, month: month, day: day)))
    }
}

@MainActor
@Test func calendarOpensInWeekAndPreservesTheDateAcrossModes() throws {
    let calendar = try gregorian()
    let leapDay = try calendar.day(2028, 2, 29)
    let navigation = CalendarNavigation(date: leapDay, calendar: calendar)
    #expect(navigation.mode == .week)
    for mode in CalendarMode.allCases {
        navigation.mode = mode
        #expect(navigation.date == leapDay)
    }
    let january = try calendar.day(2029, 1, 1)
    navigation.show(january, in: .month)
    #expect(navigation.mode == .month)
    #expect(navigation.date == january)
    navigation.show(leapDay, in: .day)
    #expect(navigation.mode == .day)
    #expect(navigation.date == leapDay)
}

@MainActor
@Test(arguments: CalendarMode.allCases)
func calendarTodayKeepsTheModeAndRequestsScrollingEvenWhenAlreadyOnToday(
    mode: CalendarMode
) throws {
    let calendar = try gregorian("Asia/Kathmandu")
    let navigation = CalendarNavigation(date: try calendar.day(2001, 1, 1), calendar: calendar)
    navigation.mode = mode
    let before = Date.now
    navigation.today()
    navigation.today()
    #expect((before...Date.now).contains(navigation.date))
    #expect(navigation.mode == mode)
    #expect(navigation.returnToNow == 2)
}

@MainActor
@Test func calendarStepsAcrossYearAndLeapDayBoundaries() throws {
    let calendar = try gregorian()
    let december = try calendar.day(2027, 12, 31)
    let navigation = CalendarNavigation(date: december, calendar: calendar)
    let january = try calendar.day(2028, 1, 7)
    navigation.step(1)
    #expect(navigation.date == january)
    navigation.step(-1)
    #expect(navigation.date == december)

    navigation.mode = .month
    navigation.step(1)
    let january31 = try calendar.day(2028, 1, 31)
    #expect(navigation.date == january31)
    navigation.step(1)
    let leapDay = try calendar.day(2028, 2, 29)
    #expect(navigation.date == leapDay)
    navigation.step(-1)
    #expect(navigation.date == january31)

    navigation.show(leapDay, in: .year)
    navigation.step(1)
    let shorterFebruary = try calendar.day(2029, 2, 28)
    #expect(navigation.date == shorterFebruary)
    navigation.step(-1)
    #expect(navigation.date == leapDay)
    navigation.mode = .day
    navigation.step(1)
    let march = try calendar.day(2028, 3, 1)
    #expect(navigation.date == march)
    navigation.step(-1)
    #expect(navigation.date == leapDay)
}

@MainActor
@Test func calendarStepsByLocalDatesThroughBothClockChanges() throws {
    let calendar = try gregorian("America/Los_Angeles")
    for (month, day, hours) in [(3, 8, 23), (11, 1, 25)] {
        let start = try calendar.day(2026, month, day)
        let next = try calendar.day(2026, month, day + 1)
        let navigation = CalendarNavigation(date: start, calendar: calendar)
        navigation.mode = .day
        navigation.step(1)
        #expect(navigation.date == next)
        #expect(navigation.date.timeIntervalSince(start) == Double(hours * 3600))
        navigation.step(-1)
        #expect(navigation.date == start)
    }
}

@Test(arguments: 1...7)
func monthGridAndWeekUseTheSameFirstWeekdayAndIncludeEveryDate(firstWeekday: Int) throws {
    let calendar = try gregorian("Europe/Berlin", firstWeekday: firstWeekday)
    let months = calendar.months(inYearOf: try calendar.day(2028, 6, 8))
    #expect(months.count == 12)
    for (index, start) in months.enumerated() {
        #expect(calendar.component(.month, from: start) == index + 1)
        let dates = calendar.monthGrid(containing: start)
        #expect([28, 35, 42].contains(dates.count))
        let first = try #require(dates.first)
        #expect(calendar.component(.weekday, from: first) == firstWeekday)
        let days = dates.filter { calendar.isDate($0, equalTo: start, toGranularity: .month) }
        let expected = try #require(calendar.range(of: .day, in: .month, for: start))
        #expect(days.map { calendar.component(.day, from: $0) } == Array(expected))
        for row in stride(from: 0, to: dates.count, by: 7) {
            let week = calendar.week(containing: dates[row + 3])
            #expect(week == Array(dates[row..<(row + 7)]))
        }
    }
}

@MainActor
@Test(arguments: 1...7)
func scrollingWeeksStayConsecutiveAcrossYearsAndClockChanges(firstWeekday: Int) throws {
    let calendar = try gregorian("Europe/Berlin", firstWeekday: firstWeekday)
    let leap = try calendar.day(2028, 2, 29)
    let start = try #require(calendar.monthGrid(containing: leap).first)
    let rows = CalendarRows(calendar: calendar, unit: .weekOfYear, start: start)

    for direction in [-1, 1] {
        for step in 0...68 {
            let index = direction * step
            #expect(rows.range.contains(index))
            let first = rows.date(at: index)
            rows.extend(around: index)
            #expect(rows.date(at: index) == first)
            #expect(calendar.component(.weekday, from: first) == firstWeekday)
            #expect(calendar.component(.hour, from: first) == 0)
        }
    }

    let days = (-68...68).flatMap { calendar.week(containing: rows.date(at: $0)) }
    let first = try #require(days.first)
    let expected = days.indices.compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    #expect(days == expected)
    #expect(days.contains(leap))
}

@MainActor
@Test func scrollingStartsWithEveryWeekOfShortAndLongMonths() throws {
    let calendar = try gregorian()
    for (month, count) in [(2, 4), (6, 5), (8, 6)] {
        let dates = calendar.monthGrid(containing: try calendar.day(2027, month, 1))
        let rows = CalendarRows(
            calendar: calendar, unit: .weekOfYear, start: try #require(dates.first))
        let visible = (0..<count).flatMap { calendar.week(containing: rows.date(at: $0)) }
        #expect(visible == dates)
        let next = try #require(calendar.date(byAdding: .day, value: count * 7, to: dates[0]))
        #expect(rows.date(at: count) == next)
    }
}

@MainActor
@Test func scrollingMonthFollowsTheMiddleWeekAndKeepsAVisibleSelection() throws {
    let calendar = try gregorian()
    let december = try calendar.day(2027, 12, 31)
    let navigation = CalendarNavigation(date: december, calendar: calendar)
    navigation.mode = .month
    let revision = navigation.overviewRevision
    let rows = CalendarRows(
        calendar: calendar, unit: .weekOfYear, start: try calendar.day(2027, 11, 29))

    navigation.followWeeks(startingAt: rows.date(at: 1), count: 6)
    #expect(navigation.date == december)
    navigation.followWeeks(startingAt: rows.date(at: 2), count: 6)
    let january = try calendar.day(2028, 1, 3)
    #expect(navigation.date == january)
    #expect(navigation.overviewRevision == revision)

    navigation.step(1)
    let february = try calendar.day(2028, 2, 3)
    #expect(navigation.date == february)
    #expect(navigation.overviewRevision != revision)
    navigation.step(-1)
    #expect(navigation.date == january)
    navigation.followWeeks(startingAt: try calendar.day(2028, 1, 10), count: 6)
    let visible = try calendar.day(2028, 1, 31)
    #expect(navigation.date == visible)
    navigation.mode = .week
    navigation.followWeeks(startingAt: rows.date(at: 20), count: 6)
    #expect(navigation.date == visible)
}

@MainActor
@Test func scrollingYearAndUsingTheArrowsPreservesLeapDay() throws {
    let calendar = try gregorian("America/Los_Angeles")
    let leap = try calendar.day(2028, 2, 29)
    let navigation = CalendarNavigation(date: leap, calendar: calendar)
    navigation.mode = .year
    let rows = CalendarRows(
        calendar: calendar, unit: .year, start: try calendar.day(2028, 1, 1))
    let revision = navigation.overviewRevision
    navigation.followYear(rows.date(at: 1))
    let shorter = try calendar.day(2029, 2, 28)
    #expect(navigation.date == shorter)
    navigation.followYear(rows.date(at: 0))
    #expect(navigation.date == leap)
    navigation.followYear(rows.date(at: -1))
    #expect(navigation.overviewRevision == revision)
    navigation.step(1)
    #expect(navigation.date == leap)
    #expect(navigation.overviewRevision != revision)

    navigation.show(shorter, in: .day)
    navigation.followYear(rows.date(at: -2))
    #expect(navigation.date == shorter)
}

@MainActor
@Test(arguments: [CalendarMode.month, .year])
func todayResetsTheOverviewEvenIfItsHeadingIsUnchanged(mode: CalendarMode) throws {
    let navigation = CalendarNavigation(calendar: try gregorian())
    navigation.mode = mode
    let revision = navigation.overviewRevision
    navigation.today()
    #expect(navigation.overviewRevision != revision)
    let afterToday = navigation.overviewRevision
    navigation.today()
    #expect(navigation.overviewRevision != afterToday)
    #expect(navigation.mode == mode)
}
