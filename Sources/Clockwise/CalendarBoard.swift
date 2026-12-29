import SwiftUI

enum CalendarColors {
    static let ink = Color.white.opacity(0.94)
    static let quiet = Color.white.opacity(0.73)
    static let rule = Color.white.opacity(0.12)
    static let highlight = Color.white.opacity(0.09)

    static func backingOpacity(
        contrast: ColorSchemeContrast, reduceTransparency: Bool
    ) -> Double {
        if reduceTransparency { return 1 }
        return contrast == .increased ? 0.85 : 0.32
    }
}

struct CalendarDayNumber: View {
    let date: Date
    let now: Date
    let calendar: Calendar
    let diameter: CGFloat
    var dimmed = false

    var body: some View {
        let today = calendar.isDate(date, inSameDayAs: now)
        Text(String(calendar.component(.day, from: date)))
            .fontWeight(today ? .semibold : nil)
            .foregroundStyle(today ? .white : CalendarColors.ink)
            .opacity(dimmed && !today ? 0.45 : 1)
            .frame(width: diameter, height: diameter)
            .background {
                if today {
                    Circle().fill(CalendarColors.highlight)
                        .overlay { Circle().strokeBorder(.white.opacity(0.89), lineWidth: 1.2) }
                }
            }
    }
}

struct CalendarBoard: View {
    @ObservedObject var navigation: CalendarNavigation
    @ObservedObject var source: CalendarHistorySource
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let timeline = navigation.mode == .day || navigation.mode == .week
        let step: TimeInterval = timeline && source.history.hasLiveSession ? 1 : 60
        let stamp = Date.now.timeIntervalSinceReferenceDate
        let start = Date(timeIntervalSinceReferenceDate: floor(stamp / step) * step)
        TimelineView(.periodic(from: start, by: step)) { timer in
            let calendar = navigation.calendar
            let week = calendar.week(containing: navigation.date)
            let now = Date.now
            VStack(spacing: 0) {
                CalendarHeader(navigation: navigation, calendar: calendar, week: week)
                Rectangle().fill(.white.opacity(0.13)).frame(height: 1)
                if source.failed {
                    HStack(spacing: 12) {
                        Text("Couldn’t load work history.")
                        Button("Retry", action: source.retry).controlSize(.small)
                    }
                    .font(.system(size: 13, weight: .medium))
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(CalendarColors.highlight)
                }
                switch navigation.mode {
                case .day, .week:
                    CalendarTimeline(
                        navigation: navigation,
                        days: navigation.mode == .day ? [navigation.date] : week,
                        now: now, calendar: calendar)
                case .month:
                    MonthGrid(navigation: navigation, now: now, calendar: calendar)
                case .year:
                    YearGrid(navigation: navigation, now: now, calendar: calendar)
                }
            }
            .environment(\.calendarHistory, source.history)
            .onChange(of: calendar.startOfDay(for: timer.date)) { source.refreshCalendar() }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundStyle(CalendarColors.ink)
            .background {
                Color.black
                    .opacity(
                        CalendarColors.backingOpacity(
                            contrast: contrast, reduceTransparency: reduceTransparency)
                    )
                    .glassEffect(.regular, in: Rectangle())
                    .ignoresSafeArea()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)
                .merge(with: NotificationCenter.default.publisher(for: .NSSystemClockDidChange))
                .receive(on: DispatchQueue.main)
        ) { _ in source.refreshCalendar() }
        .preferredColorScheme(.dark)
        .environment(\.colorScheme, .dark)
    }
}

private struct ModePicker: View {
    @ObservedObject var navigation: CalendarNavigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let width: CGFloat = 68

    var body: some View {
        HStack(spacing: 0) {
            ForEach(CalendarMode.allCases, id: \.self) { mode in
                let selected = navigation.mode == mode
                Button {
                    navigation.mode = mode
                } label: {
                    Text(mode.title)
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .frame(width: width, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ModeButtonStyle(selected: selected))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help("\(mode.title)  ·  ⌘\(mode.rawValue + 1)")
            }
        }
        .background(alignment: .leading) {
            Capsule()
                .fill(.white.opacity(0.17))
                .overlay { Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.7) }
                .frame(width: width, height: 26)
                .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
                .offset(x: width * CGFloat(navigation.mode.rawValue))
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: navigation.mode)
        }
        .padding(4)
        .background {
            Capsule().fill(.black.opacity(0.035)).glassEffect(.regular, in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.1), lineWidth: 0.75) }
        }
    }
}

private struct ModeButtonStyle: ButtonStyle {
    let selected: Bool
    @StateObject private var hover = HoverState()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white.opacity(selected || hover.active ? 1 : 0.83))
            .background {
                Capsule().fill(.white.opacity(!selected && hover.active ? 0.11 : 0))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hover.active)
            }
            .opacity(configuration.isPressed ? 0.62 : 1)
            .onHover { hover.active = $0 }
    }
}

struct CalendarHeader: View {
    @ObservedObject var navigation: CalendarNavigation
    let calendar: Calendar
    let week: [Date]

    var body: some View {
        HStack(spacing: 30) {
            title
                .font(.system(size: 21))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            ModePicker(navigation: navigation).fixedSize()
            paging.fixedSize()
        }
        // Keep clear of the standard close, minimize and zoom buttons in the title bar.
        .padding(.leading, 94)
        .padding(.trailing, 19)
        .frame(height: 60)
    }

    private var paging: some View {
        HStack(spacing: 4) {
            Button {
                navigation.step(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 25, height: 25).contentShape(Rectangle())
            }
            .accessibilityLabel("Previous")
            Button {
                navigation.today()
            } label: {
                Text("Today").frame(width: 63, height: 25).contentShape(Rectangle())
            }
            Button {
                navigation.step(1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 25, height: 25).contentShape(Rectangle())
            }
            .accessibilityLabel("Next")
        }
        .buttonStyle(.plain)
        .font(.system(size: 13, weight: .medium))
        .padding(3)
        .background(.white.opacity(0.07), in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.16)).allowsHitTesting(false) }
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
                ).fontWeight(.semibold)
                Text(year(navigation.date)).foregroundStyle(CalendarColors.quiet)
            case .week
            where week.count == 7
                && !calendar.isDate(week[0], equalTo: week[6], toGranularity: .month):
                Text(month(week[0])).fontWeight(.semibold)
                if year(week[0]) != year(week[6]) {
                    Text(year(week[0])).foregroundStyle(CalendarColors.quiet)
                }
                Text("–")
                Text(month(week[6])).fontWeight(.semibold)
                Text(year(week[6])).foregroundStyle(CalendarColors.quiet)
            case .year:
                Text(year(navigation.date)).fontWeight(.semibold)
            default:
                Text(month(navigation.date)).fontWeight(.semibold)
                Text(year(navigation.date)).foregroundStyle(CalendarColors.quiet)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
