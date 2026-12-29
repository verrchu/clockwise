import Foundation

/// A visible part of a work session on one day's local, 24-hour ruler.
struct TimelineBlock: Identifiable {
    static let minimumTarget: CGFloat = 14

    struct ID: Hashable {
        let session: Int64
        let start: Date
    }

    let session: WorkSession
    let interval: Range<Date>
    let hours: Range<CGFloat>
    let live: Bool
    private(set) var lane = 0
    private(set) var laneCount = 1

    var id: ID { ID(session: session.id, start: interval.lowerBound) }

    // At a clock change, the wall time at the end of one slice can differ from
    // the wall time at the start of the next, even at the same instant.
    var clockRange: String {
        func label(_ hour: CGFloat) -> String {
            let minutes = Int((hour * 60).nextUp)
            return String(format: "%02d:%02d", minutes / 60, minutes % 60)
        }
        return label(hours.lowerBound) + "–" + label(hours.upperBound)
    }

    static func hour(_ date: Date, calendar: Calendar) -> CGFloat {
        let parts = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let subsecond = CGFloat(parts.nanosecond ?? 0) / 1e9
        return (CGFloat(minutes * 60 + (parts.second ?? 0)) + subsecond) / 3600
    }

    static func arrange(
        _ sessions: [WorkSession], on day: Date, calendar: Calendar, now: Date
    ) -> [Self] {
        guard !sessions.isEmpty, let bounds = calendar.dateInterval(of: .day, for: day) else {
            return []
        }
        let transition = calendar.timeZone.nextDaylightSavingTimeTransition(after: bounds.start)
        var blocks = [Self]()
        for session in sessions {
            // A new live segment starts with a marker even before its first second elapses.
            let live =
                session.end == nil && session.start <= now && bounds.start <= now
                && now < bounds.end
            if live && (now == session.start || now == bounds.start || now == transition) {
                let at = hour(now, calendar: calendar)
                blocks.append(
                    Self(session: session, interval: now..<now, hours: at..<at, live: true))
            }
            guard let interval = session.interval(on: day, calendar: calendar, at: now) else {
                continue
            }
            // The ruler skips no rows and has no repeated hour. Split at a clock change so a
            // gap stays empty in spring and repeated wall-clock times can share lanes in autumn.
            var parts = [interval]
            if let transition, interval.lowerBound < transition, transition < interval.upperBound {
                parts = [interval.lowerBound..<transition, transition..<interval.upperBound]
            }
            for part in parts {
                let start = hour(part.lowerBound, calendar: calendar)
                let end: CGFloat
                if part.upperBound == bounds.end {
                    end = 24
                } else if part.upperBound == transition {
                    let before = part.upperBound.addingTimeInterval(-1)
                    end = min(24, hour(before, calendar: calendar) + 1.0 / 3600)
                } else {
                    end = hour(part.upperBound, calendar: calendar)
                }
                guard start < end else { continue }
                blocks.append(
                    Self(
                        session: session, interval: part, hours: start..<end,
                        live: live && part.upperBound == now && now != transition))
            }
        }

        blocks.sort {
            if $0.hours.lowerBound != $1.hours.lowerBound {
                return $0.hours.lowerBound < $1.hours.lowerBound
            }
            if $0.hours.upperBound != $1.hours.upperBound {
                return $0.hours.upperBound > $1.hours.upperBound
            }
            if $0.session.id != $1.session.id { return $0.session.id < $1.session.id }
            return $0.interval.lowerBound < $1.interval.lowerBound
        }
        // Every member of a connected group keeps the same width, even as shorter sessions end.
        var first = 0
        while first < blocks.count {
            var ends = [CGFloat]()
            var latest = blocks[first].hours.upperBound
            var next = first
            repeat {
                let range = blocks[next].hours
                if let free = ends.firstIndex(where: { $0 <= range.lowerBound }) {
                    blocks[next].lane = free
                    ends[free] = range.upperBound
                } else {
                    blocks[next].lane = ends.count
                    ends.append(range.upperBound)
                }
                latest = max(latest, range.upperBound)
                next += 1
            } while next < blocks.count && blocks[next].hours.lowerBound < latest
            for i in first..<next { blocks[i].laneCount = ends.count }
            first = next
        }
        return blocks
    }

    func frame(width: CGFloat, hourHeight: CGFloat) -> CGRect {
        let pad = min(width / 4, width > 260 ? 8 : 3)
        let stride = (width - 2 * pad) / CGFloat(laneCount)
        let inset = laneCount == 1 ? 0 : min(stride * 0.1, width > 260 ? 3 : 1)
        let height = (hours.upperBound - hours.lowerBound) * hourHeight
        let gap = min(1.25, height * 0.08)
        return CGRect(
            x: pad + stride * CGFloat(lane) + inset,
            y: hours.lowerBound * hourHeight + gap,
            width: stride - 2 * inset, height: height - 2 * gap)
    }

    // At low zoom the transparent click targets of short strips can overlap. Let any
    // such click reveal their complete sessions in order, even on a subpixel strip.
    func inspectionGroup(among blocks: [Self], width: CGFloat, hourHeight: CGFloat) -> [Self] {
        let target = frame(width: width, hourHeight: hourHeight)
        guard target.height < Self.minimumTarget else { return [self] }
        var seen = Set<Int64>()
        return blocks.filter { other in
            let nearby = other.frame(width: width, hourHeight: hourHeight)
            return nearby.height < Self.minimumTarget
                && abs(nearby.midY - target.midY) < Self.minimumTarget
                && nearby.minX < target.maxX && target.minX < nearby.maxX
                && seen.insert(other.session.id).inserted
        }.sorted {
            ($0.session.start, $0.session.id) < ($1.session.start, $1.session.id)
        }
    }
}
