import SwiftUI

struct CalendarTimeline: View {
    @ObservedObject var navigation: CalendarNavigation
    let days: [Date]
    let now: Date
    let calendar: Calendar

    private let gutter: CGFloat = 66
    private let hour: CGFloat = 52
    private let inset: CGFloat = 15
    private let timeAnchor = UnitPoint(x: 0.5, y: 0.535)
    private var week: Bool { days.count > 1 }

    private var currentColumn: Int? {
        days.firstIndex { calendar.isDate($0, inSameDayAs: now) }
    }

    private var currentTime: CGFloat {
        CGFloat(calendar.component(.hour, from: now))
            + CGFloat(calendar.component(.minute, from: now)) / 60
    }

    var body: some View {
        VStack(spacing: 0) {
            dayLabels.frame(height: 40)
            Rectangle().fill(CalendarColors.rule).frame(height: 1)
            ZStack(alignment: .leading) {
                columns
                Text("all-day")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(CalendarColors.quiet)
                    .frame(width: gutter - 7, alignment: .trailing)
            }
            .frame(height: 28)
            Rectangle().fill(.white.opacity(0.21)).frame(height: 2)
            ScrollViewReader { reader in
                ScrollView(.vertical) {
                    hours
                        .padding(.vertical, inset)
                        .background { columns }
                        .overlay(alignment: .topLeading) {
                            if let index = currentColumn {
                                marker(index: index).allowsHitTesting(false)
                            }
                        }
                }
                .scrollBounceBehavior(.basedOnSize)
                .onAppear { reader.scrollTo(Int(currentTime), anchor: timeAnchor) }
                .onChange(of: navigation.returnToNow) { _, _ in
                    reader.scrollTo(Int(currentTime), anchor: timeAnchor)
                }
            }
        }
    }

    @ViewBuilder private var dayLabels: some View {
        if week {
            HStack(spacing: 0) {
                Color.clear.frame(width: gutter)
                ForEach(days, id: \.self) { date in
                    let current = calendar.isDate(date, inSameDayAs: now)
                    let color =
                        calendar.isDateInWeekend(date) ? CalendarColors.quiet : CalendarColors.ink
                    Button {
                        navigation.show(date, in: .day)
                    } label: {
                        HStack(spacing: 3) {
                            Text(date.formatted(calendar.dateStyle.weekday(.abbreviated)))
                            Text(String(calendar.component(.day, from: date)))
                                .fontWeight(current ? .semibold : .regular)
                                .foregroundStyle(current ? Color.white : color)
                                .frame(width: 26, height: 26)
                                .background(current ? CalendarColors.red : .clear, in: Circle())
                        }
                        .font(.system(size: 16))
                        .foregroundStyle(color)
                        .padding(.trailing, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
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
                Rectangle()
                    .fill(week && calendar.isDateInWeekend(date) ? CalendarColors.weekend : .clear)
                    .overlay(alignment: .leading) {
                        if week && date != days.first {
                            Rectangle().fill(CalendarColors.rule).frame(width: 1)
                        }
                    }
            }
        }
    }

    private var hours: some View {
        VStack(spacing: 0) {
            ForEach(0...24, id: \.self) { tick in
                HStack(spacing: 0) {
                    Text(String(format: "%02d:00", tick % 24))
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(CalendarColors.quiet)
                        .padding(.trailing, 7)
                        .frame(width: gutter, alignment: .trailing)
                        .opacity(
                            currentColumn != nil && abs(CGFloat(tick) - currentTime) * hour < 20
                                ? 0 : 1)
                    Rectangle().fill(CalendarColors.rule).frame(height: 1)
                }
                .frame(height: tick == 24 ? 0 : hour, alignment: .top)
                .offset(y: -8)
                .id(tick)
            }
        }
    }

    private func marker(index: Int) -> some View {
        GeometryReader { space in
            let columnWidth = (space.size.width - gutter) / CGFloat(days.count)
            let x = week ? gutter + columnWidth * CGFloat(index) : gutter - 7
            let y = inset + currentTime * hour
            let hours = calendar.component(.hour, from: now)
            let minutes = calendar.component(.minute, from: now)
            ZStack(alignment: .topLeading) {
                Rectangle().fill(CalendarColors.red.opacity(0.32))
                    .frame(width: space.size.width - gutter + 7, height: 1)
                    .offset(x: gutter - 7, y: y)
                Rectangle().fill(CalendarColors.red)
                    .frame(width: week ? columnWidth : columnWidth + 7, height: 2)
                    .offset(x: x, y: y - 1)
                if week {
                    Circle().fill(CalendarColors.red)
                        .overlay { Circle().stroke(CalendarColors.canvas, lineWidth: 1) }
                        .frame(width: 9, height: 9)
                        .offset(x: x - 4.5, y: y - 4.5)
                }
                Text(String(format: "%02d:%02d", hours, minutes))
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 19)
                    .background(CalendarColors.red, in: Capsule())
                    .offset(x: gutter - 55, y: y - 9.5)
            }
        }
    }
}
