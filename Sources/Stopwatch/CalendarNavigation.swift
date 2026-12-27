import Combine
import Foundation

enum CalendarMode: Int, CaseIterable {
    case day, week, month, year

    var title: String {
        switch self {
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        }
    }

    var unit: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
}

@MainActor
final class CalendarNavigation: ObservableObject {
    let calendar: Calendar
    @Published var mode = CalendarMode.week {
        didSet { if mode != oldValue { preferredDay = nil } }
    }
    @Published private(set) var date: Date
    @Published private(set) var returnToNow = 0

    // A toolbar command starts a new grid at its destination. Following a scroll must
    // leave the grid in place, even when it changes the month or year in the heading.
    private(set) var overviewRevision = 0

    // Paging through February should bring January 31 back when reversing direction.
    private var preferredDay: Int?

    init(date: Date = .now, calendar: Calendar = .localGregorian) {
        self.calendar = calendar
        self.date = date
    }

    func step(_ delta: Int) {
        overviewRevision += 1
        advance(delta)
    }

    private func advance(_ delta: Int) {
        let origin = calendar.startOfDay(for: date)
        guard let destination = calendar.date(byAdding: mode.unit, value: delta, to: origin) else {
            return
        }
        guard mode == .month || mode == .year else {
            show(destination, in: mode)
            return
        }
        let desired = preferredDay ?? calendar.component(.day, from: origin)
        guard let span = calendar.range(of: .day, in: .month, for: destination),
            let start = calendar.dateInterval(of: .month, for: destination)?.start,
            let result = calendar.date(
                byAdding: .day, value: min(desired, span.count) - 1, to: start)
        else { return }
        date = result
        preferredDay = desired
    }

    func followWeeks(startingAt first: Date, count: Int) {
        guard mode == .month, count > 0,
            let middle = calendar.date(byAdding: .day, value: count * 7 / 2, to: first),
            let end = calendar.date(byAdding: .weekOfYear, value: count, to: first)
        else { return }
        // Keep the selected day while it's still in the visible primary month.
        guard
            !(first..<end).contains(date)
                || !calendar.isDate(date, equalTo: middle, toGranularity: .month)
        else { return }
        preferredDay = nil
        date = middle
    }

    func followYear(_ start: Date) {
        guard mode == .year else { return }
        let delta = calendar.component(.year, from: start) - calendar.component(.year, from: date)
        if delta != 0 { advance(delta) }
    }

    func today() {
        show(.now, in: mode)
        returnToNow += 1
    }

    func show(_ destination: Date, in newMode: CalendarMode) {
        overviewRevision += 1
        preferredDay = nil
        date = destination
        mode = newMode
    }
}

extension Calendar {
    static var localGregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .autoupdatingCurrent
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = Calendar.autoupdatingCurrent.firstWeekday
        return calendar
    }

    var dateStyle: Date.FormatStyle {
        Date.FormatStyle(calendar: self, timeZone: timeZone)
    }

    func week(containing date: Date) -> [Date] {
        guard let start = dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        return (0..<7).compactMap { self.date(byAdding: .day, value: $0, to: start) }
    }

    // Include adjacent dates so every row begins on the user's first weekday.
    func monthGrid(containing date: Date) -> [Date] {
        guard let start = dateInterval(of: .month, for: date)?.start,
            let days = range(of: .day, in: .month, for: start)?.count
        else { return [] }
        let leading = (component(.weekday, from: start) - firstWeekday + 7) % 7
        let slots = (leading + days + 6) / 7 * 7
        return (0..<slots).compactMap {
            self.date(byAdding: .day, value: $0 - leading, to: start)
        }
    }

    func months(inYearOf date: Date) -> [Date] {
        guard let start = dateInterval(of: .year, for: date)?.start else { return [] }
        return (0..<12).compactMap { self.date(byAdding: .month, value: $0, to: start) }
    }
}
