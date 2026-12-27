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
            dateHeader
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
                    .offset(x: gutter - 55, y: y - 9.5)
            }
        }
    }
}
