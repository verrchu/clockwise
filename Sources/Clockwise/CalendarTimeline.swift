import SwiftUI

struct CalendarTimeline: View {
    @ObservedObject var navigation: CalendarNavigation
    let days: [Date]
    let now: Date
    let calendar: Calendar

    @Environment(\.calendarHistory) private var history

    private let gutter: CGFloat = 66
    private var week: Bool { days.count > 1 }

    private var currentColumn: Int? {
        days.firstIndex { calendar.isDate($0, inSameDayAs: now) }
    }

    private var currentTime: CGFloat {
        TimelineBlock.hour(now, calendar: calendar)
    }

    var body: some View {
        // Read the SwiftUI environment before crossing into the scroll view's NSHostingView.
        let columnsOfWork = days.map { day in
            TimelineBlock.arrange(history.sessions(on: day), on: day, calendar: calendar, now: now)
        }
        VStack(spacing: 0) {
            dateHeader
            TimelineScroll(now: currentTime, returnToNow: navigation.returnToNow) { pinned in
                GeometryReader { area in
                    let height = area.size.height / 24
                    hours(height: height, pinned: pinned)
                        .background { columns }
                        .overlay {
                            HStack(spacing: 0) {
                                ForEach(columnsOfWork.indices, id: \.self) { i in
                                    TimelineWork(
                                        blocks: columnsOfWork[i], calendar: calendar, now: now)
                                }
                            }
                            .padding(.leading, gutter)
                        }
                        .overlay(alignment: .topLeading) {
                            if let index = currentColumn {
                                marker(index: index, hour: height).allowsHitTesting(false)
                            }
                        }
                }
            }
        }
    }

    var dateHeader: some View {
        VStack(spacing: 0) {
            dayLabels.frame(height: 52)
            Rectangle().fill(.white.opacity(0.18)).frame(height: 1)
        }
    }

    @ViewBuilder private var dayLabels: some View {
        if week {
            HStack(spacing: 0) {
                Color.clear.frame(width: gutter)
                ForEach(days, id: \.self) { date in
                    let current = calendar.isDate(date, inSameDayAs: now)
                    Button {
                        navigation.show(date, in: .day)
                    } label: {
                        HStack(spacing: 6) {
                            Text(date.formatted(calendar.dateStyle.weekday(.abbreviated)))
                                .textCase(.uppercase)
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(0.65)
                                .foregroundStyle(current ? .white : CalendarColors.quiet)
                            CalendarDayNumber(
                                date: date, now: now, calendar: calendar, diameter: 31
                            )
                            .font(.system(size: 17))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        date.formatted(calendar.dateStyle.weekday(.wide).month(.wide).day().year()))
                }
            }
        } else if let day = days.first {
            Text(day.formatted(calendar.dateStyle.weekday(.wide)))
                .font(.system(size: 18))
                .padding(.leading, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var columns: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: gutter)
            ForEach(days, id: \.self) { date in
                Color.clear
                    .overlay(alignment: .leading) {
                        if week && date != days.first {
                            Rectangle().fill(CalendarColors.rule).frame(width: 1)
                        }
                    }
            }
        }
    }

    private func hours(height: CGFloat, pinned: ClosedRange<CGFloat>?) -> some View {
        let step = TimelineScale.labelStep(hourHeight: height)
        let nowY = currentColumn == nil ? nil : markerCenter(hour: height)
        return VStack(spacing: 0) {
            ForEach(0..<24) { hour in
                ZStack(alignment: .topLeading) {
                    if height >= 360 {
                        Canvas { context, size in
                            var ticks = Path()
                            for minute in 1..<60 where !minute.isMultiple(of: 5) {
                                let y = CGFloat(minute) * size.height / 60
                                ticks.addRect(CGRect(x: gutter, y: y, width: 5, height: 1))
                            }
                            context.fill(ticks, with: .color(.white.opacity(0.24)))
                        }
                    }
                    ForEach(Array(stride(from: 0, to: 60, by: step)), id: \.self) { minute in
                        let y = CGFloat(minute) * height / 60
                        let offset = TimelineScale.labelOffset(
                            at: hour * 60 + minute, hourHeight: height, marker: nowY, pinned: pinned
                        )
                        tick(hour: hour, minute: minute, offset: offset, detailed: step < 60)
                            .offset(y: y)
                    }
                }
                .frame(height: height, alignment: .top)
            }
        }
    }

    private func tick(hour: Int, minute: Int, offset: CGFloat?, detailed: Bool) -> some View {
        let whole = minute == 0
        let minor = !minute.isMultiple(of: 15)
        let label =
            minor ? String(format: ":%02d", minute) : String(format: "%02d:%02d", hour, minute)
        return HStack(spacing: 0) {
            Text(label)
                .accessibilityLabel(String(format: "%02d:%02d", hour, minute))
                .font(.system(size: minor ? 11 : whole ? 13 : 12))
                .monospacedDigit()
                .foregroundStyle(whole && detailed ? CalendarColors.ink : CalendarColors.quiet)
                .padding(.trailing, 7)
                .frame(width: gutter, alignment: .trailing)
                .opacity(offset == nil ? 0 : (minor ? 0.84 : 1))
                .offset(y: offset ?? 0)
            Rectangle()
                .fill(whole && detailed ? Color.white.opacity(0.24) : CalendarColors.rule)
                .opacity(minor ? 0.66 : 1)
                .frame(height: 1)
        }
        .frame(height: 1)
    }

    private func markerCenter(hour: CGFloat) -> CGFloat {
        min(max(10.5, currentTime * hour), 24 * hour - 10.5)
    }

    private func marker(index: Int, hour: CGFloat) -> some View {
        GeometryReader { space in
            let columnWidth = (space.size.width - gutter) / CGFloat(days.count)
            let x = week ? gutter + columnWidth * CGFloat(index) : gutter - 7
            let y = currentTime * hour
            let hours = calendar.component(.hour, from: now)
            let minutes = calendar.component(.minute, from: now)
            ZStack(alignment: .topLeading) {
                Rectangle().fill(.white.opacity(0.18))
                    .frame(width: space.size.width - gutter + 7, height: 1)
                    .offset(x: gutter - 7, y: y)
                Rectangle().fill(.white.opacity(0.75))
                    .frame(width: week ? columnWidth : columnWidth + 7, height: 2)
                    .offset(x: x, y: y - 1)
                if week {
                    Circle().fill(Color(white: 0.12))
                        .overlay { Circle().stroke(.white, lineWidth: 1.5) }
                        .frame(width: 9, height: 9)
                        .offset(x: x - 4.5, y: y - 4.5)
                }
                Text(String(format: "%02d:%02d", hours, minutes))
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 19)
                    .background(CalendarColors.highlight, in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.68)) }
                    .offset(x: gutter - 55, y: markerCenter(hour: hour) - 9.5)
            }
        }
    }
}
