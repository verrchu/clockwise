import SwiftUI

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
            ForEach(0..<(dates.count / 7), id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7) { column in
                        day(dates[7 * row + column], column: column)
                    }
                }
                .overlay(alignment: .top) {
                    Rectangle().fill(CalendarColors.rule).frame(height: 1)
                }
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
        let months = calendar.months(inYearOf: navigation.date)
        VStack(spacing: 12) {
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
