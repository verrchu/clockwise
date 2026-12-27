import SwiftUI

enum CalendarColors {
    static let canvas = Color(red: 0.118, green: 0.118, blue: 0.122)
    static let ink = Color.white.opacity(0.94)
    static let quiet = Color.white.opacity(0.59)
    static let rule = Color.white.opacity(0.145)
    static let weekend = Color.white.opacity(0.032)
    static let red = Color(red: 1, green: 0.267, blue: 0.227)
}

struct CalendarBoard: View {
    @ObservedObject var navigation: CalendarNavigation

    var body: some View {
        TimelineView(.everyMinute) { timer in
            let calendar = navigation.calendar
            let week = calendar.week(containing: navigation.date)
            VStack(spacing: 0) {
                ModePicker(navigation: navigation)
                    .frame(height: 54)
                DateHeading(navigation: navigation, calendar: calendar, week: week)
                    .padding(.horizontal, 20)
                    .frame(height: 46)
                switch navigation.mode {
                case .day, .week:
                    CalendarTimeline(
                        navigation: navigation,
                        days: navigation.mode == .day ? [navigation.date] : week,
                        now: timer.date, calendar: calendar)
                case .month:
                    MonthGrid(navigation: navigation, now: timer.date, calendar: calendar)
                case .year:
                    YearGrid(navigation: navigation, now: timer.date, calendar: calendar)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundStyle(CalendarColors.ink)
            .background(CalendarColors.canvas)
        }
        .preferredColorScheme(.dark)
        .environment(\.colorScheme, .dark)
    }
}

private struct ModePicker: View {
    @ObservedObject var navigation: CalendarNavigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(CalendarMode.allCases, id: \.self) { mode in
                let index = mode.rawValue
                Button {
                    navigation.mode = mode
                } label: {
                    Text(mode.title)
                        .font(.system(size: 13, weight: .medium))
                        .frame(width: 68, height: 26)
                        .contentShape(Capsule())
                }
                .buttonStyle(TapStyle())
                .accessibilityAddTraits(navigation.mode == mode ? .isSelected : [])
                .overlay(alignment: .leading) {
                    if index > 0 && navigation.mode != mode && navigation.mode.rawValue != index - 1
                    {
                        Rectangle().fill(CalendarColors.rule).frame(width: 1, height: 15)
                    }
                }
            }
        }
        .background(alignment: .leading) {
            Capsule()
                .fill(.white.opacity(0.16))
                .frame(width: 68, height: 26)
                .offset(x: 68 * CGFloat(navigation.mode.rawValue))
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: navigation.mode)
        }
        .padding(4)
        .glassEffect(.regular, in: Capsule())
    }
}

private struct DateHeading: View {
    @ObservedObject var navigation: CalendarNavigation
    let calendar: Calendar
    let week: [Date]

    var body: some View {
        HStack(spacing: 4) {
            title
                .font(.system(size: 30))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                navigation.step(-1)
            } label: {
                Image(systemName: "chevron.left").frame(width: 25, height: 25)
            }
            .accessibilityLabel("Previous")
            Button {
                navigation.today()
            } label: {
                Text("Today").frame(width: 63, height: 25)
            }
            Button {
                navigation.step(1)
            } label: {
                Image(systemName: "chevron.right").frame(width: 25, height: 25)
            }
            .accessibilityLabel("Next")
        }
        .buttonStyle(TapStyle(filled: true))
        .font(.system(size: 13, weight: .medium))
    }

    private func month(_ date: Date) -> String {
        date.formatted(calendar.dateStyle.month(.wide))
    }

    private func year(_ date: Date) -> String {
        String(calendar.component(.year, from: date))
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            switch navigation.mode {
            case .day:
                Text(
                    "\(month(navigation.date)) \(calendar.component(.day, from: navigation.date)),"
                ).bold()
                Text(year(navigation.date))
            case .week
            where week.count == 7
                && !calendar.isDate(week[0], equalTo: week[6], toGranularity: .month):
                Text(month(week[0])).bold()
                if year(week[0]) != year(week[6]) {
                    Text(year(week[0]))
                }
                Text("–")
                Text(month(week[6])).bold()
                Text(year(week[6]))
            case .year:
                Text(year(navigation.date)).bold()
            default:
                Text(month(navigation.date)).bold()
                Text(year(navigation.date))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TapStyle: ButtonStyle {
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(CalendarColors.ink)
            .background(
                .white.opacity(configuration.isPressed ? 0.22 : filled ? 0.10 : 0),
                in: Capsule()
            )
            .contentShape(Capsule())
    }
}
