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

    func interval(on day: Date, calendar: Calendar, at now: Date) -> Range<Date>? {
        guard let bounds = calendar.dateInterval(of: .day, for: day) else { return nil }
        let lower = max(start, bounds.start)
        let upper = min(end ?? now, bounds.end)
        return lower < upper ? lower..<upper : nil
    }
}

extension WorkSession: FetchableRecord {
    init(row: Row) throws {
        id = try row.decode(forColumn: "id")
        taskID = try row.decode(forColumn: "task_id")
        name = try row.decode(forColumn: "name")
        let from: Double = try row.decode(forColumn: "started_at")
        let to: Double? = try row.decode(forColumn: "finish")
        guard from.isFinite, to?.isFinite != false else { throw StorageError.damaged }
        start = Date(timeIntervalSince1970: from)
        end = to.map(Date.init(timeIntervalSince1970:))
        elapsedSeconds = end == nil ? nil : try row.decode(forColumn: "elapsed_seconds")
    }
}
