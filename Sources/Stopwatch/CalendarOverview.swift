import SwiftUI

// Keep stable row IDs and a bounded document in both directions. Prepending
// weeks in a live scroll can shift its leading edge and trigger yet more inserts.
@MainActor
final class CalendarRows: ObservableObject {
    private let calendar: Calendar
    let unit: Calendar.Component
    let range = -52..<52
    @Published private(set) var origin: Date
    @Published var first: Int? = 0

    init(calendar: Calendar, unit: Calendar.Component, start: Date) {
        self.calendar = calendar
        self.unit = unit
        origin = start
    }

    func date(at offset: Int) -> Date {
        calendar.date(byAdding: unit, value: offset, to: origin) ?? origin
    }

    func recenterIfNeeded() {
        guard let first, abs(first) >= range.count / 4 else { return }
        // Once the gesture and its momentum settle, move the visible week or
        // year to the center of the document without moving it on screen.
        origin = date(at: first)
        self.first = 0
    }
}

// A year fills the window. A deliberate short swipe should turn the page
// without asking for half a window of travel or skipping years on a fast flick.
struct YearPaging: ScrollTargetBehavior {
    static func landing(from start: CGFloat, toward proposed: CGFloat, height: CGFloat) -> CGFloat {
        guard height > 0 else { return proposed }
        let current = (start / height).rounded()
        let distance = (proposed - start) / height
        let step: CGFloat = abs(distance) < 0.18 ? 0 : (distance > 0 ? 1 : -1)
        return (current + step) * height
    }

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.y = Self.landing(
            from: context.originalTarget.rect.minY, toward: target.rect.minY,
            height: context.containerSize.height)
        target.anchor = .top
    }
}

// A mouse notch normally moves only a few points, less than the snap distance.
// Match AppKit's line step to one visible row, leaving precise input to the scroll view.
private struct WheelStep: NSViewRepresentable {
    final class Marker: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updateStep()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            updateStep()
        }

        func updateStep() {
            if bounds.height > 0 { enclosingScrollView?.verticalLineScroll = bounds.height }
        }
    }

    func makeNSView(context: Context) -> Marker { Marker() }
    func updateNSView(_ view: Marker, context: Context) { view.updateStep() }
}

private struct OverviewRows<Row: View>: View {
    @StateObject private var rows: CalendarRows
    private let visibleCount: Int
    private let onScroll: (Date) -> Void
    private let row: (Date) -> Row

    init(
        calendar: Calendar, unit: Calendar.Component, start: Date, visibleCount: Int,
        onScroll: @escaping (Date) -> Void, @ViewBuilder row: @escaping (Date) -> Row
    ) {
        _rows = StateObject(
            wrappedValue: CalendarRows(calendar: calendar, unit: unit, start: start))
        self.visibleCount = visibleCount
        self.onScroll = onScroll
        self.row = row
    }

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(rows.range, id: \.self) { offset in
                    row(rows.date(at: offset))
                        .containerRelativeFrame(.vertical, count: visibleCount, span: 1, spacing: 0)
                }
            }
            .scrollTargetLayout()
            .background {
                WheelStep()
                    .containerRelativeFrame(.vertical, count: visibleCount, span: 1, spacing: 0)
                    .allowsHitTesting(false)
            }
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(
            rows.unit == .year
                ? AnyScrollTargetBehavior(YearPaging())
                : AnyScrollTargetBehavior(.viewAligned(limitBehavior: .never, anchor: .top))
        )
        .scrollPosition(id: $rows.first, anchor: .top)
        .onChange(of: rows.first) { _, offset in
            guard let offset else { return }
            onScroll(rows.date(at: offset))
        }
        .onScrollPhaseChange { _, phase in
            if phase == .idle { rows.recenterIfNeeded() }
        }
    }
}

struct MonthGrid: View {
    @ObservedObject var navigation: CalendarNavigation
    let now: Date
    let calendar: Calendar

    var body: some View {
        let dates = calendar.monthGrid(containing: navigation.date)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(dates.prefix(7), id: \.self) { date in
                    Text(date.formatted(calendar.dateStyle.weekday(.abbreviated)))
                        .font(.system(size: 16))
                        .foregroundStyle(
                            calendar.isDateInWeekend(date)
                                ? CalendarColors.quiet : CalendarColors.ink
                        )
                        .padding(.trailing, 14)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .frame(height: 40)
            if let start = dates.first {
                let count = 6
                OverviewRows(
                    calendar: calendar, unit: .weekOfYear, start: start, visibleCount: count,
                    onScroll: { navigation.followWeeks(startingAt: $0, count: count) }
                ) { first in
                    HStack(spacing: 0) {
                        ForEach(Array(calendar.week(containing: first).enumerated()), id: \.element)
                        {
                            column, date in
                            day(date, column: column)
                        }
                    }
                    .overlay(alignment: .top) {
                        Rectangle().fill(CalendarColors.rule).frame(height: 1)
                    }
                }
                .id(navigation.overviewRevision)
            }
        }
    }

    private func day(_ date: Date, column: Int) -> some View {
        let current = calendar.isDate(date, inSameDayAs: now)
        let outside = !calendar.isDate(date, equalTo: navigation.date, toGranularity: .month)
        let weekend = calendar.isDateInWeekend(date)
        return Button {
            navigation.show(date, in: .day)
        } label: {
            Text(String(calendar.component(.day, from: date)))
                .font(.system(size: 16, weight: current ? .semibold : .regular))
                .foregroundStyle(
                    current ? Color.white : weekend ? CalendarColors.quiet : CalendarColors.ink
                )
                .opacity(outside && !current ? 0.45 : 1)
                .frame(width: 28, height: 28)
                .background(current ? CalendarColors.red : .clear, in: Circle())
                .padding(.top, 5)
                .padding(.trailing, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .background(weekend ? CalendarColors.weekend : .clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            date.formatted(calendar.dateStyle.weekday(.wide).month(.wide).day().year())
        )
        .overlay(alignment: .leading) {
            if column != 0 { Rectangle().fill(CalendarColors.rule).frame(width: 1) }
        }
    }
}

struct YearGrid: View {
    @ObservedObject var navigation: CalendarNavigation
    let now: Date
    let calendar: Calendar

    var body: some View {
        if let start = calendar.dateInterval(of: .year, for: navigation.date)?.start {
            OverviewRows(
                calendar: calendar, unit: .year, start: start, visibleCount: 1,
                onScroll: navigation.followYear
            ) { year in
                page(year)
            }
            .id(navigation.overviewRevision)
        }
    }

    private func page(_ year: Date) -> some View {
        let months = calendar.months(inYearOf: year)
        return VStack(spacing: 12) {
            ForEach(0..<(months.count / 4), id: \.self) { row in
                HStack(spacing: 35) {
                    ForEach(0..<4) { column in
                        month(months[row * 4 + column])
                    }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    private func month(_ start: Date) -> some View {
        let dates = calendar.monthGrid(containing: start)
        return VStack(spacing: 0) {
            Button {
                navigation.show(start, in: .month)
            } label: {
                Text(start.formatted(calendar.dateStyle.month(.wide)))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(CalendarColors.red)
                    .padding(.leading, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 25)
            HStack(spacing: 0) {
                ForEach(dates.prefix(7), id: \.self) { date in
                    Text(date.formatted(calendar.dateStyle.weekday(.narrow)))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(CalendarColors.quiet)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 18)
            GeometryReader { space in
                let height = space.size.height / 6
                let width = space.size.width / 7
                ForEach(dates.indices, id: \.self) { i in
                    let date = dates[i]
                    if calendar.isDate(date, equalTo: start, toGranularity: .month) {
                        miniatureDay(date, size: min(height, 22))
                            .frame(width: width, height: height)
                            .position(
                                x: (CGFloat(i % 7) + 0.5) * width,
                                y: (CGFloat(i / 7) + 0.5) * height)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func miniatureDay(_ date: Date, size: CGFloat) -> some View {
        let today = calendar.isDate(date, inSameDayAs: now)
        let weekend = calendar.isDateInWeekend(date)
        return Button {
            navigation.show(date, in: .day)
        } label: {
            Text(String(calendar.component(.day, from: date)))
                .font(.system(size: 12, weight: today ? .semibold : .medium))
                .foregroundStyle(
                    today ? Color.white : weekend ? CalendarColors.quiet : CalendarColors.ink
                )
                .frame(width: size, height: size)
                .background(today ? CalendarColors.red : .clear, in: Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(
            date.formatted(calendar.dateStyle.weekday(.wide).month(.wide).day().year()))
    }
}
