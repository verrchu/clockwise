import SwiftUI

private struct CalendarHistoryKey: EnvironmentKey {
    static let defaultValue = CalendarHistory.empty
}

extension EnvironmentValues {
    var calendarHistory: CalendarHistory {
        get { self[CalendarHistoryKey.self] }
        set { self[CalendarHistoryKey.self] = newValue }
    }
}

extension CalendarColors {
    static let live = Color(red: 0.43, green: 0.99, blue: 0.78)
}

extension WorkSession {
    private static let palette = [
        Color(red: 0.36, green: 0.92, blue: 0.76),
        Color(red: 0.54, green: 0.73, blue: 1),
        Color(red: 0.77, green: 0.64, blue: 1),
        Color(red: 1, green: 0.78, blue: 0.47),
        Color(red: 1, green: 0.60, blue: 0.64),
        Color(red: 0.47, green: 0.83, blue: 0.97),
        Color(red: 1, green: 0.72, blue: 0.51),
        Color(red: 0.66, green: 0.84, blue: 0.50),
        Color(red: 0.95, green: 0.60, blue: 0.82),
    ]

    var taskColor: Color { Self.palette[Int(max(1, taskID) - 1) % Self.palette.count] }
}

/// Keep original bounds and IDs even for a session that crosses local midnight.
/// Build the index once per query so each day can look up just its own work.
struct CalendarHistory: Sendable {
    static let empty = CalendarHistory(sessions: [], calendar: .localGregorian, now: .distantPast)

    private let calendar: Calendar
    private let days: [Date: [WorkSession]]
    let hasLiveSession: Bool

    init(
        sessions: [WorkSession], calendar: Calendar, now: Date,
        limitedTo range: Range<Date>? = nil
    ) {
        self.calendar = calendar
        var index: [Date: [WorkSession]] = [:]
        // A backward adjustment can put the saved start on a future date. Project
        // the one live row before sorting and assigning it to the current local day.
        var rows = sessions
        if let live = rows.lastIndex(where: { $0.end == nil && $0.start > now }) {
            rows[live] = rows[live].positioned(at: now)
        }
        for session in rows.sorted(by: { ($0.start, $0.id) < ($1.start, $1.id) }) {
            let start = max(session.start, range?.lowerBound ?? session.start)
            let finish = session.finish(at: now)
            let end = min(finish, range?.upperBound ?? finish)
            // Index a new live row even at the exact instant of its start or midnight.
            let live = session.end == nil && (range?.contains(now) ?? true)
            var cursor = start
            while cursor < end || (live && cursor == now) {
                guard let day = calendar.dateInterval(of: .day, for: cursor), day.end > cursor
                else { break }
                index[day.start, default: []].append(session)
                cursor = day.end
            }
        }
        days = index
        hasLiveSession = index[calendar.startOfDay(for: now)]?.contains { $0.end == nil } == true
    }

    func sessions(on day: Date) -> [WorkSession] {
        days[calendar.startOfDay(for: day)] ?? []
    }
}
