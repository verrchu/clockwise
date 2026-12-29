import Combine
import Foundation

struct CalendarHistoryRequest: Equatable, Sendable {
    let range: Range<Date>
    let calendar: Calendar
    let today: Date
    let revision: Int

    init?(date: Date, mode: CalendarMode, calendar: Calendar, now: Date, revision: Int) {
        // Freeze the system time zone for this read and its day index.
        var calendar = calendar
        if calendar.timeZone == .autoupdatingCurrent { calendar.timeZone = .current }
        self.calendar = calendar
        self.today = calendar.startOfDay(for: now)
        self.revision = revision
        guard let span = calendar.dateInterval(of: mode.unit, for: date) else { return nil }
        // The overview grids scroll through neighboring pages before the header changes.
        if mode == .month || mode == .year {
            guard let from = calendar.date(byAdding: mode.unit, value: -1, to: span.start),
                let to = calendar.date(byAdding: mode.unit, value: 1, to: span.end)
            else { return nil }
            range = from..<to
        } else {
            range = span.start..<span.end
        }
    }

    @concurrent func index(_ rows: [WorkSession], at now: Date) async -> CalendarHistory {
        CalendarHistory(sessions: rows, calendar: calendar, now: now, limitedTo: range)
    }
}

/// A kept-alive calendar window subscribes only while visible. Its subscription does
/// not observe the one-second timer samples or checkpoint commits.
@MainActor
final class CalendarHistorySource: ObservableObject {
    @Published private(set) var history = CalendarHistory.empty
    @Published private(set) var failed = false
    private(set) var pending: Task<Void, Never>?
    private var request: CalendarHistoryRequest?
    private var requestedAt = Date.distantPast
    private var subscription: AnyCancellable?
    private let navigation: CalendarNavigation
    private let session: TimerSession?
    private let now: () -> Date

    init(
        navigation: CalendarNavigation, session: TimerSession?,
        now: @escaping () -> Date = Date.init
    ) {
        self.navigation = navigation
        self.session = session
        self.now = now
    }

    func setVisible(_ visible: Bool) {
        guard let session, visible != (subscription != nil) else { return }
        if visible {
            subscription = Publishers.CombineLatest3(
                navigation.$date, navigation.$mode, session.workHistoryChanges
            ).sink { [weak self] date, mode, revision in
                self?.load(date: date, mode: mode, revision: revision)
            }
        } else {
            subscription = nil
            pending?.cancel()
            pending = nil
            request = nil
            history = .empty
            failed = false
        }
    }

    func refreshCalendar() {
        guard let revision = request?.revision else { return }
        load(date: navigation.date, mode: navigation.mode, revision: revision)
    }

    func retry() {
        guard failed, let revision = request?.revision else { return }
        request = nil
        load(date: navigation.date, mode: navigation.mode, revision: revision)
    }

    private func load(date: Date, mode: CalendarMode, revision: Int) {
        let time = now()
        guard let session,
            let next = CalendarHistoryRequest(
                date: date, mode: mode, calendar: navigation.calendar, now: time, revision: revision
            ),
            // A backward adjustment can invalidate the live row even within a day
            // and even while its first query is still in flight.
            request != next || time < requestedAt
        else { return }
        pending?.cancel()
        if failed { failed = false }
        // Keep overlapping dates in place as the next scroll page arrives. Drop any
        // superseded live row, old time zone or unrelated dates immediately.
        if let old = request,
            old.revision != revision || old.calendar != next.calendar
                || old.today != next.today || !old.range.overlaps(next.range)
        {
            history = .empty
        }
        request = next
        requestedAt = time
        pending = Task { [weak self] in
            do {
                let rows = try await session.workHistory(in: next.range)
                let value = await next.index(rows, at: time)
                guard !Task.isCancelled, self?.request == next else { return }
                self?.history = value
            } catch {
                guard !Task.isCancelled, self?.request == next else { return }
                self?.history = .empty
                self?.failed = true
            }
        }
    }
}
