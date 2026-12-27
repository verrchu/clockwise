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
