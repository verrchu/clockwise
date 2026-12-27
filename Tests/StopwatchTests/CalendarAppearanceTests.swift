import SwiftUI
import Testing

@testable import Stopwatch

@Test func calendarGlassDarkensForContrastAndCanBecomeOpaque() {
    #expect(CalendarColors.backingOpacity(contrast: .standard, reduceTransparency: false) == 0.32)
    #expect(CalendarColors.backingOpacity(contrast: .increased, reduceTransparency: false) == 0.85)
    for contrast in [ColorSchemeContrast.standard, .increased] {
        #expect(CalendarColors.backingOpacity(contrast: contrast, reduceTransparency: true) == 1)
    }
}

@MainActor
@Test(arguments: [CGFloat(1), 2])
func calendarNumbersMatchOnWeekdaysAndWeekendsAndDistinguishToday(scale: CGFloat) throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US")
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    let wednesday = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 16)))
    let saturday = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 16)))
    let sunday = try #require(calendar.date(from: DateComponents(year: 2027, month: 5, day: 16)))
    let later = try #require(calendar.date(byAdding: .day, value: 1, to: sunday))

    // Compare the same numeral in each month. Sample the outline separately from
    // the digits so subpixel differences at the round edge do not affect the test.
    func opacity(_ date: Date, now: Date, dimmed: Bool = false) throws -> (
        ink: CGFloat, rim: CGFloat
    ) {
        let renderer = ImageRenderer(
            content: CalendarDayNumber(
                date: date, now: now, calendar: calendar, diameter: 28, dimmed: dimmed
            )
            .font(.system(size: 16))
            .environment(\.displayScale, scale))
        renderer.scale = scale
        let image = try #require(renderer.cgImage)
        let pixels = NSBitmapImageRep(cgImage: image)
        let rim = try #require(pixels.colorAt(x: image.width / 2, y: 0))
        let ink = (2..<(image.width - 2)).compactMap {
            pixels.colorAt(x: $0, y: image.height / 2)?.alphaComponent
        }.max()
        return (try #require(ink), rim.alphaComponent)
    }

    let weekday = try opacity(wednesday, now: later)
    #expect(weekday.ink > 0.8)
    for date in [wednesday, saturday, sunday] {
        let normal = try opacity(date, now: later)
        let outsideMonth = try opacity(date, now: later, dimmed: true)
        let today = try opacity(date, now: date, dimmed: true)
        #expect(abs(normal.ink - weekday.ink) < 0.01)
        #expect(normal.rim == 0)
        #expect(outsideMonth.ink < 0.5)
        #expect(today.ink > 0.8)
        #expect(today.rim > 0.65)
    }
}

@MainActor
@Test(arguments: CalendarMode.allCases)
func calendarHeaderFitsOneRowAtMinimumWidthEvenAcrossYears(mode: CalendarMode) throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = 2
    let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 30)))
    let navigation = CalendarNavigation(date: date, calendar: calendar)
    navigation.mode = mode
    let header = CalendarHeader(
        navigation: navigation, calendar: calendar, week: calendar.week(containing: date))
    let renderer = ImageRenderer(content: header)
    renderer.proposedSize = ProposedViewSize(width: 970, height: nil)
    var actual: CGSize?
    renderer.render { size, _ in actual = size }
    #expect(actual == CGSize(width: 970, height: 60))
}

@MainActor
@Test(arguments: [CalendarMode.day, .week], [CGFloat(970), 1170])
func calendarHoursBeginImmediatelyBelowTheDatesAndOneRule(mode: CalendarMode, width: CGFloat) throws
{
    let date = Date(timeIntervalSinceReferenceDate: 0)
    let navigation = CalendarNavigation(date: date)
    navigation.mode = mode
    let calendar = navigation.calendar
    let timeline = CalendarTimeline(
        navigation: navigation, days: mode == .day ? [date] : calendar.week(containing: date),
        now: date, calendar: calendar)
    let renderer = ImageRenderer(content: timeline.dateHeader)
    renderer.proposedSize = ProposedViewSize(width: width, height: nil)
    var actual: CGSize?
    renderer.render { size, _ in actual = size }
    let size = try #require(actual)
    #expect(size.width.rounded() == width)
    #expect(size.height == 53)
}
