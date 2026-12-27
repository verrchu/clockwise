import Foundation
import Testing

@testable import Stopwatch

private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 20_700)!
    return calendar
}()
private let midnight = local.startOfDay(for: Date(timeIntervalSince1970: 0))

private func session(
    _ id: Int64, _ start: Double, _ end: Double?, on day: Date = midnight
) -> WorkSession {
    WorkSession(
        id: id, taskID: 1, name: "Writing", start: day.addingTimeInterval(start),
        end: end.map(day.addingTimeInterval), elapsedSeconds: end.map { Int64($0 - start) })
}

@Test func timelineKeepsTouchingShortSessionsSeparateAtEveryZoom() throws {
    let rows = [
        session(1, -30, 0), session(2, 0, 600), session(3, 600, 900),
        session(4, 900, 1080), session(5, 1080, 1081), session(6, 86400, 86460),
    ]
    let blocks = TimelineBlock.arrange(rows, on: midnight, calendar: local, now: midnight)
    #expect(blocks.map(\.session.id) == [2, 3, 4, 5])
    #expect(blocks.allSatisfy { $0.lane == 0 && $0.laneCount == 1 })
    #expect(blocks.first?.clockRange == "00:00–00:10")
    for height: CGFloat in [518 / 24, 52, 622] {
        let frames = blocks.map { $0.frame(width: 128, hourHeight: height) }
        for (a, b) in zip(frames, frames.dropFirst()) {
            #expect(a.maxY <= b.minY)
        }
        let tiny = try #require(frames.last)
        #expect(tiny.height > 0 && tiny.height <= height / 3600)
    }
}

@Test func timelineGroupsCrowdedClickTargetsInChronologicalOrder() throws {
    let rows = [
        session(1, 0, 600), session(2, 600, 900), session(3, 900, 1080), session(4, 5400, 6000),
    ]
    let blocks = TimelineBlock.arrange(rows, on: midnight, calendar: local, now: midnight)
    let last = try #require(blocks.first { $0.session.id == 3 })
    let group = last.inspectionGroup(among: blocks, width: 130, hourHeight: 52)
    #expect(group.map(\.session.id) == [1, 2, 3])
    let zoomed = last.inspectionGroup(among: blocks, width: 130, hourHeight: 622)
    #expect(zoomed.map(\.session.id) == [3])
}

@Test func timelineSizesTheWholeOverlapChainAndReusesFreeLanes() {
    // At 09:00 three sessions start together. A fourth reuses the first free lane at
    // 10:00 and overlaps a fifth. At 13:00 a new group gets the whole column back.
    let rows = [
        session(1, 9 * 3600, 11 * 3600), session(2, 9 * 3600, 10 * 3600),
        session(3, 9 * 3600, 10 * 3600), session(4, 10 * 3600, 12 * 3600),
        session(5, 11 * 3600, 13 * 3600), session(6, 13 * 3600, 14 * 3600),
    ]
    let blocks = TimelineBlock.arrange(
        rows.reversed(), on: midnight, calendar: local, now: midnight)
    #expect(blocks.map(\.session.id) == rows.map(\.id))
    #expect(blocks.map(\.lane) == [0, 1, 2, 1, 0, 0])
    #expect(blocks.map(\.laneCount) == [3, 3, 3, 3, 3, 1])
    for width: CGFloat in [120, 157.5, 1018] {
        let frames = blocks.map { $0.frame(width: width, hourHeight: 52) }
        for (i, frame) in frames.enumerated() {
            #expect(frame.minX >= 0 && frame.maxX <= width)
            #expect(!frames.dropFirst(i + 1).contains { $0.intersects(frame) })
        }
    }
}

@Test func timelineClipsLiveWorkToEachDayAndTracksTheNowLine() throws {
    let live = session(1, -1200, nil)
    let yesterday = midnight.addingTimeInterval(-1)
    let prior = try #require(
        TimelineBlock.arrange(
            [live], on: yesterday, calendar: local, now: midnight
        ).first)
    #expect(!prior.live)
    #expect(prior.clockRange == "23:40–24:00")
    #expect(prior.interval == live.start..<midnight)
    for offset in [0.0, 1.0, 3600.25] {
        let now = midnight.addingTimeInterval(offset)
        let current = try #require(
            TimelineBlock.arrange(
                [live], on: midnight, calendar: local, now: now
            ).first)
        #expect(current.live)
        #expect(current.id == TimelineBlock.ID(session: live.id, start: midnight))
        #expect(current.interval == midnight..<now)
        #expect(current.hours.lowerBound == 0)
        #expect(current.hours.upperBound == TimelineBlock.hour(now, calendar: local))
        #expect(abs(current.hours.upperBound * 3600 - offset) < 0.0001)
    }
}

@Test(arguments: [true, false])
func timelineSplitsAtLocalClockChangesWithoutDuplicatingWork(spring: Bool) throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let date = DateComponents(year: 2026, month: spring ? 3 : 11, day: spring ? 8 : 1)
    let day = try #require(calendar.date(from: date))
    let work = session(1, 4500, 9900, on: day)
    let blocks = TimelineBlock.arrange([work], on: day, calendar: calendar, now: day)
    let times = blocks.map(\.clockRange)
    if spring {
        #expect(times == ["01:15–02:00", "03:00–03:45"])
        #expect(blocks.map(\.laneCount) == [1, 1])
    } else {
        #expect(times == ["01:00–01:45", "01:15–02:00"])
        #expect(blocks.map(\.laneCount) == [2, 2])
    }
    #expect(Set(blocks.map(\.id)).count == 2)
    #expect(blocks.map { work.elapsedSeconds(in: $0.interval, at: day) } == [2700, 2700])
    #expect(blocks.allSatisfy { $0.session == work })
}
