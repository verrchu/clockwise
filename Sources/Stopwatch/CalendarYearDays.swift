import SwiftUI

/// A Year page has hundreds of day buttons. Give each month one drawing surface and
/// create its accessibility elements only when requested. Month titles stay SwiftUI buttons.
struct YearDays: NSViewRepresentable {
    let month: Date
    let calendar: Calendar
    let now: Date
    let history: CalendarHistory
    let open: (Date) -> Void

    func makeNSView(context: Context) -> Grid { Grid() }

    func updateNSView(_ view: Grid, context: Context) {
        view.update(self, rightToLeft: context.environment.layoutDirection == .rightToLeft)
    }

    struct Day: Equatable {
        let date: Date
        let number: Int
        let slot: Int
        let today: Bool
        let seconds: TimeInterval
        let live: Bool

        var summary: String { CalendarActivity.summary(seconds, live: live) }
    }

    var days: [Day] {
        let dates = calendar.monthGrid(containing: month)
        return dates.enumerated().compactMap { slot, date in
            guard calendar.isDate(date, equalTo: month, toGranularity: .month) else { return nil }
            let activity = CalendarActivity(
                day: date, calendar: calendar, now: now, sessions: history.sessions(on: date))
            return Day(
                date: date, number: calendar.component(.day, from: date), slot: slot,
                today: calendar.isDate(date, inSameDayAs: now), seconds: activity.occupiedSeconds,
                live: activity.hasLiveWork)
        }
    }

    final class Grid: NSView, NSViewToolTipOwner {
        private var days: [Day] = []
        private var rightToLeft = false
        private var dateStyle = Date.FormatStyle()
        private var open: ((Date) -> Void)?
        private var pressed: Date? {
            didSet { if oldValue != pressed { needsDisplay = true } }
        }
        private var buttons: [DayButton]?
        private var tooltipSize: NSSize?

        func update(_ month: YearDays, rightToLeft: Bool) {
            open = month.open
            let days = month.days
            let style = month.calendar.dateStyle.weekday(.wide).month(.wide).day().year()
            guard self.days != days || self.rightToLeft != rightToLeft || dateStyle != style
            else { return }
            if self.days.first?.date != days.first?.date { pressed = nil }
            if self.days.first?.slot != days.first?.slot || self.days.count != days.count
                || self.rightToLeft != rightToLeft
            {
                tooltipSize = nil
                needsLayout = true
            }
            self.days = days
            self.rightToLeft = rightToLeft
            dateStyle = style
            buttons = nil
            needsDisplay = true
        }

        // Six rows keep all twelve months aligned. Leave the leading and trailing slots
        // empty. AppKit accessibility frames use the same bottom-up coordinates.
        func cell(_ day: Day) -> NSRect {
            let width = bounds.width / 7
            let height = bounds.height / 6
            let column = rightToLeft ? 6 - day.slot % 7 : day.slot % 7
            return NSRect(
                x: CGFloat(column) * width, y: CGFloat(5 - day.slot / 7) * height,
                width: width, height: height)
        }

        func day(at point: NSPoint) -> Day? {
            days.first { cell($0).contains(point) }
        }

        override func layout() {
            super.layout()
            guard bounds.size != tooltipSize else { return }
            tooltipSize = bounds.size
            removeAllToolTips()
            guard !bounds.isEmpty else { return }
            for (index, day) in days.enumerated() {
                let frame = cell(day)
                addToolTip(frame, owner: self, userData: nil)
                buttons?[index].setAccessibilityFrameInParentSpace(frame)
            }
        }

        func view(
            _ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint,
            userData: UnsafeMutableRawPointer?
        ) -> String {
            day(at: point)?.summary ?? ""
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            pressed = day(at: convert(event.locationInWindow, from: nil))?.date
        }

        override func mouseUp(with event: NSEvent) {
            defer { pressed = nil }
            if let pressed, pressed == day(at: convert(event.locationInWindow, from: nil))?.date {
                open?(pressed)
            }
        }

        override func isAccessibilityElement() -> Bool { true }
        override func accessibilityRole() -> NSAccessibility.Role? { .group }

        private final class DayButton: NSAccessibilityElement {
            var press: (() -> Bool)?

            override func accessibilityPerformPress() -> Bool {
                press?() ?? false
            }
        }

        override func accessibilityChildren() -> [Any]? {
            if let buttons { return buttons }
            let elements = days.map { day in
                let button = DayButton()
                button.setAccessibilityRole(.button)
                button.setAccessibilityParent(self)
                button.setAccessibilityLabel(day.date.formatted(dateStyle))
                button.setAccessibilityValue(day.summary)
                button.setAccessibilityFrameInParentSpace(cell(day))
                button.press = { [weak self] in
                    guard let self, let open, days.contains(where: { $0.date == day.date })
                    else { return false }
                    open(day.date)
                    return true
                }
                return button
            }
            buttons = elements
            return elements
        }

        // Shape each number once, then position it at the center of every matching cell.
        private struct Number {
            let line: CTLine
            let baseline: CGPoint
            init(_ day: Int, today: Bool = false) {
                let font = NSFont.systemFont(ofSize: 12, weight: today ? .semibold : .medium)
                let text = NSAttributedString(
                    string: String(day),
                    attributes: [
                        .font: font,
                        .foregroundColor: today ? NSColor.white : NSColor(CalendarColors.ink),
                    ])
                line = CTLineCreateWithAttributedString(text)
                let width = CTLineGetTypographicBounds(line, nil, nil, nil)
                baseline = CGPoint(x: -width / 2, y: (font.ascender + font.descender) / 2)
            }
        }

        private static let numbers = (1...31).map { Number($0) }

        override func draw(_ dirtyRect: NSRect) {
            guard let context = NSGraphicsContext.current?.cgContext else { return }
            context.textMatrix = .identity
            for day in days {
                let frame = cell(day)
                guard frame.intersects(dirtyRect) else { continue }
                if day.date == pressed { context.setAlpha(0.55) }
                if day.today || day.live || day.seconds > 0 {
                    drawMark(for: day, in: frame)
                }
                let text =
                    day.today ? Number(day.number, today: true) : Self.numbers[day.number - 1]
                context.textPosition = CGPoint(
                    x: frame.midX + text.baseline.x, y: frame.midY - text.baseline.y)
                CTLineDraw(text.line, context)
                if day.date == pressed { context.setAlpha(1) }
            }
        }

        private func drawMark(for day: Day, in cell: NSRect) {
            let side = min(21, cell.height)
            let circle = NSRect(
                x: cell.midX - side / 2, y: cell.midY - side / 2, width: side, height: side)
            if day.seconds > 0 || day.live {
                let color = day.live ? CalendarColors.live : Color(red: 0.58, green: 0.81, blue: 1)
                NSColor(color.opacity(CalendarActivity.shade(day.seconds, live: day.live)))
                    .setFill()
                NSBezierPath(ovalIn: circle).fill()
            }
            if day.today {
                NSColor(CalendarColors.highlight).setFill()
                NSBezierPath(ovalIn: circle).fill()
                NSColor.white.withAlphaComponent(0.89).setStroke()
                let ring = NSBezierPath(ovalIn: circle.insetBy(dx: 0.6, dy: 0.6))
                ring.lineWidth = 1.2
                ring.stroke()
            }
        }
    }
}
