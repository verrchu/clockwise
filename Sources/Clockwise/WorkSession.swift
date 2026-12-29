import Foundation
import GRDB

/// One work row, including its original bounds even when only part of it is visible.
/// A nil end follows the display clock without polling the database.
struct WorkSession: Identifiable, Equatable, Sendable {
    let id: Int64
    let taskID: Int64
    let name: String
    let start: Date
    let end: Date?
    // Closed rows use the timer's measured duration. An open row has only a checkpoint,
    // so callers should use the live timer reading until the next transition.
    let elapsedSeconds: Int64?
    var liveSince: ContinuousClock.Instant?
    // Only the calendar's projected copy needs to distinguish these two timestamps.
    var originalStart: Date?

    static func projectedStart(at now: Date, since: ContinuousClock.Instant?) -> Date {
        let seconds = since?.duration(to: .now).components.seconds ?? 0
        return now.addingTimeInterval(-Double(max(0, seconds)))
    }

    func positioned(at now: Date) -> WorkSession {
        guard end == nil, start > now else { return self }
        return WorkSession(
            id: id, taskID: taskID, name: name,
            start: Self.projectedStart(at: now, since: liveSince),
            end: nil, elapsedSeconds: nil, liveSince: liveSince, originalStart: start)
    }

    // Keep the original timestamps for display. If the clock moved back across the
    // start, use the measured duration for placement, just as the range query does.
    func finish(at now: Date) -> Date {
        guard let end else { return now }
        return end > start ? end : start.addingTimeInterval(Double(elapsedSeconds ?? 0))
    }

    func elapsedSeconds(at now: Date) -> Int64 {
        if let elapsedSeconds { return elapsedSeconds }
        if let liveSince { return max(0, liveSince.duration(to: .now).components.seconds) }
        return Int64(max(0, now.timeIntervalSince(start)))
    }

    func interval(on day: Date, calendar: Calendar, at now: Date) -> Range<Date>? {
        guard let bounds = calendar.dateInterval(of: .day, for: day) else { return nil }
        let lower = max(start, bounds.start)
        let upper = min(finish(at: now), bounds.end)
        return lower < upper ? lower..<upper : nil
    }

    // Round at the shared boundary so all days add up to the exact saved reading.
    func elapsedSeconds(on day: Date, calendar: Calendar, at now: Date) -> Int64 {
        guard let part = interval(on: day, calendar: calendar, at: now) else { return 0 }
        return elapsedSeconds(in: part, at: now)
    }

    func elapsedSeconds(in part: Range<Date>, at now: Date) -> Int64 {
        let total = elapsedSeconds(at: now)
        let end = finish(at: now)
        func cumulative(_ boundary: Date) -> Int64 {
            if boundary <= start { return 0 }
            if boundary >= end { return total }
            let fraction = boundary.timeIntervalSince(start) / end.timeIntervalSince(start)
            return Int64((Double(total) * fraction).rounded())
        }
        return cumulative(part.upperBound) - cumulative(part.lowerBound)
    }
}

extension WorkSession: FetchableRecord {
    init(row: Row) throws {
        id = try row.decode(forColumn: "id")
        taskID = try row.decode(forColumn: "task_id")
        name = try row.decode(forColumn: "name")
        let from: Double = try row.decode(forColumn: "started_at")
        let to: Double? = try row.decode(forColumn: "ended_at")
        guard from.isFinite, to?.isFinite != false else { throw StorageError.damaged }
        start = Date(timeIntervalSince1970: from)
        end = to.map(Date.init(timeIntervalSince1970:))
        elapsedSeconds = end == nil ? nil : try row.decode(forColumn: "elapsed_seconds")
    }
}
