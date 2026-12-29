import AppKit
import Testing

@testable import Clockwise

@MainActor
struct CalendarYearDaysTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = .gmt
        return calendar
    }

    private func february(_ year: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: 2, day: 1)))
    }

    @Test(arguments: [false, true])
    func positionsDatesAcrossYearsAndLeavesEmptySlotsAlone(rightToLeft: Bool) throws {
        let grid = YearDays.Grid(frame: NSRect(x: 0, y: 0, width: 210, height: 120))
        let leap = try february(2028)
        let next = try february(2029)
        for start in [leap, next, leap] {
            let month = YearDays(month: start, calendar: calendar, now: leap, history: .empty) {
                _ in
            }
            grid.update(month, rightToLeft: rightToLeft)
            let count = start == leap ? 29 : 28
            #expect(month.days.count == count)
            let offset = start == leap ? 1 : 3
            for slot in 0..<42 {
                let col = rightToLeft ? 6 - slot % 7 : slot % 7
                let point = NSPoint(x: col * 30 + 15, y: (5 - slot / 7) * 20 + 10)
                let day = grid.day(at: point)
                let number = slot - offset + 1
                if (1...count).contains(number) {
                    #expect(day?.number == number)
                    #expect(
                        day?.date == calendar.date(byAdding: .day, value: number - 1, to: start))
                } else {
                    #expect(day == nil)
                }
            }
        }
    }

    @Test func datesShareTheirTooltipAccessibilityAndActionAfterResizing() throws {
        let first = try february(2028)
        let leap = try #require(calendar.date(byAdding: .day, value: 28, to: first))
        let now = leap.addingTimeInterval(90)
        let session = WorkSession(
            id: 1, taskID: 1, name: "Writing", start: leap, end: nil, elapsedSeconds: nil)
        let history = CalendarHistory(sessions: [session], calendar: calendar, now: now)
        var opened: Date?
        let month = YearDays(month: first, calendar: calendar, now: now, history: history) {
            opened = $0
        }
        // Keep the window offscreen. Check the screen frame used by VoiceOver as well
        // as the local hit area, since they use different axes in a flipped view.
        _ = NSApplication.shared
        let window = NSWindow(
            contentRect: NSRect(x: 20, y: 35, width: 400, height: 230),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let grid = YearDays.Grid(frame: NSRect(x: 10, y: 25, width: 210, height: 120))
        window.contentView?.addSubview(grid)
        grid.update(month, rightToLeft: false)
        grid.layoutSubtreeIfNeeded()
        let children = try #require(grid.accessibilityChildren() as? [NSAccessibilityElement])
        #expect(children.count == 29)
        let button = try #require(children.last)
        #expect(button.accessibilityRole() == .button)
        #expect(button.isAccessibilityElement())
        #expect(
            button.accessibilityLabel()
                == leap.formatted(
                    calendar.dateStyle.weekday(.wide).month(.wide).day().year()))
        #expect(
            button.accessibilityFrameInParentSpace() == NSRect(x: 30, y: 20, width: 30, height: 20))

        grid.setFrameSize(NSSize(width: 350, height: 180))
        grid.layoutSubtreeIfNeeded()
        let frame = button.accessibilityFrameInParentSpace()
        #expect(frame == NSRect(x: 50, y: 30, width: 50, height: 30))
        #expect(button.accessibilityFrame() == window.convertToScreen(grid.convert(frame, to: nil)))
        let point = NSPoint(x: frame.midX, y: frame.midY)
        let screen = window.convertPoint(toScreen: grid.convert(point, to: nil))
        #expect(grid.accessibilityHitTest(screen) as? NSAccessibilityElement === button)
        let day = try #require(grid.day(at: point))
        #expect(day.today && day.live)
        #expect(day.seconds == 90)
        let hint = grid.view(grid, stringForToolTip: 0, point: point, userData: nil)
        #expect(hint == CalendarActivity.summary(90, live: true))
        #expect(button.accessibilityValue() as? String == hint)
        #expect(button.accessibilityPerformPress())
        #expect(opened == leap)

        let empty = YearDays(month: first, calendar: calendar, now: now, history: .empty) { _ in }
        grid.update(empty, rightToLeft: false)
        let replacement = try #require(grid.day(at: point))
        #expect(replacement.today && !replacement.live)
        #expect(replacement.seconds == 0)
        #expect(replacement.summary == "No work recorded")

        let next = YearDays(
            month: try february(2029), calendar: calendar, now: now, history: .empty
        ) { _ in }
        grid.update(next, rightToLeft: false)
        #expect(!button.accessibilityPerformPress())
    }

    @Test func firstClickOpensADateOnlyWhenReleasedOnIt() throws {
        let first = try february(2028)
        let point = NSPoint(x: 45, y: 110)
        var opened: Date?
        let month = YearDays(month: first, calendar: calendar, now: first, history: .empty) {
            opened = $0
        }
        let grid = YearDays.Grid(frame: NSRect(x: 0, y: 0, width: 210, height: 120))
        grid.update(month, rightToLeft: false)
        func mouse(_ type: NSEvent.EventType, at point: NSPoint) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: type, location: grid.convert(point, to: nil), modifierFlags: [],
                    timestamp: 0, windowNumber: 0, context: nil,
                    eventNumber: 1, clickCount: 1, pressure: 1))
        }
        let down = try mouse(.leftMouseDown, at: point)
        #expect(grid.acceptsFirstMouse(for: down))
        grid.mouseDown(with: down)
        grid.mouseUp(with: try mouse(.leftMouseUp, at: .zero))
        #expect(opened == nil)
        grid.mouseDown(with: down)
        grid.mouseUp(with: try mouse(.leftMouseUp, at: point))
        #expect(opened == first)
    }
}
