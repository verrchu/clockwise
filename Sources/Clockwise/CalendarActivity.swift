import Foundation

/// A local day's work. A task row reports the time credited to that task, while the
/// annual view measures how much of the day was occupied by any work.
struct CalendarActivity {
    struct TaskTotal: Identifiable {
        let session: WorkSession
        var seconds: Int64 = 0
        var live = false

        var id: Int64 { session.taskID }

        var duration: String {
            let minutes = seconds / 60
            if minutes < 1 { return "<1m" }
            if minutes < 60 { return "\(minutes)m" }
            return String(format: "%lld:%02lld", minutes / 60, minutes % 60)
        }
    }

    let day: Date
    let calendar: Calendar
    let now: Date
    let sessions: [WorkSession]

    private func live(_ session: WorkSession) -> Bool {
        session.end == nil && calendar.isDate(day, inSameDayAs: now)
    }

    var tasks: [TaskTotal] {
        var totals = [Int64: TaskTotal]()
        for session in sessions {
            let seconds = session.elapsedSeconds(on: day, calendar: calendar, at: now)
            totals[session.taskID, default: TaskTotal(session: session)].seconds += seconds
            if live(session) { totals[session.taskID]?.live = true }
        }
        return totals.values.sorted {
            if $0.live != $1.live { return $0.live }
            if $0.seconds != $1.seconds { return $0.seconds > $1.seconds }
            return $0.id < $1.id
        }
    }

    // CalendarHistory indexes sessions by start time. Only the part beyond the latest
    // covered instant adds to the shading, including for nested or chained intervals.
    var occupiedSeconds: TimeInterval {
        guard !sessions.isEmpty, let bounds = calendar.dateInterval(of: .day, for: day) else {
            return 0
        }
        var end = bounds.start
        var seconds: TimeInterval = 0
        for session in sessions {
            let from = max(session.start, end)
            let until = min(session.finish(at: now), bounds.end)
            guard until > from else { continue }
            seconds += until.timeIntervalSince(from)
            end = until
        }
        return seconds
    }

    var hasLiveWork: Bool { sessions.contains(where: live) }

    static func shade(_ seconds: TimeInterval, live: Bool) -> Double {
        guard seconds > 0 || live else { return 0 }
        let base = live ? 0.32 : 0.12
        return base + (0.52 - base) * min(1, seconds / (6 * 3600))
    }

    static func summary(_ seconds: TimeInterval, live: Bool) -> String {
        guard seconds > 0 || live else { return "No work recorded" }
        let minutes = Int(seconds / 60)
        let work =
            minutes < 1
            ? "<1m"
            : Duration.seconds(minutes * 60).formatted(
                .units(allowed: [.hours, .minutes], width: .abbreviated))
        return "\(work) worked" + (live ? " · Live" : "")
    }
}
