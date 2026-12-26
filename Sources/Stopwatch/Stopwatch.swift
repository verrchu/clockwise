import Foundation

enum Stopwatch: Equatable {
    struct Reading: Equatable {
        let session: Duration
        let total: Duration
    }

    enum Action: Equatable {
        case start, choose, back, pause, pauseImmediately
        case chooseBreak
        case setBreakMinutes(Int)
        case takeBreak
    }

    enum Controls: Equatable {
        case readings, choices
        // Distinguish two trips to the picker during the same work session.
        case picker(minutes: Int, opened: ContinuousClock.Instant)
    }

    static let breakStep = 5
    static let maximumBreakMinutes = 60

    case ready
    case running(since: ContinuousClock.Instant, previous: Duration, controls: Controls)
    case paused(Reading)
    case onBreak(Reading, since: ContinuousClock.Instant, planned: Duration)

    var breakMinutes: Int? {
        guard case .running(_, _, .picker(let minutes, _)) = self else { return nil }
        return minutes
    }

    var breakStart: ContinuousClock.Instant? {
        guard case .onBreak(_, let since, _) = self else { return nil }
        return since
    }

    var plannedBreakDuration: Duration? {
        guard case .onBreak(_, _, let planned) = self else { return nil }
        return planned
    }

    var isRunning: Bool {
        if case .running = self { return true }
        return false
    }

    var isChoosing: Bool {
        guard case .running(_, _, let controls) = self else { return false }
        return controls != .readings
    }

    var primaryAction: Action? {
        if self == .ready || isChoosing { return nil }
        return isRunning ? .choose : .start
    }

    func reading(at now: ContinuousClock.Instant = .now) -> Reading {
        switch self {
        case .ready:
            return Reading(session: .zero, total: .zero)
        case .running(let since, let previous, _):
            let session = since.duration(to: now)
            return Reading(session: session, total: previous + session)
        case .paused(let last), .onBreak(let last, _, _):
            return last
        }
    }

    /// Round once when a session ends, whether by switching tasks, pausing or taking a break.
    func completedReading(at now: ContinuousClock.Instant) -> Reading {
        guard case .running(let since, let previous, _) = self else { return reading(at: now) }
        let elapsed = since.duration(to: now)
        let rounded = Duration.seconds(elapsed.roundedSeconds)
        return Reading(session: rounded, total: previous + rounded)
    }

    func nextDisplayChange(after now: ContinuousClock.Instant) -> ContinuousClock.Instant? {
        let since: ContinuousClock.Instant
        switch self {
        case .ready, .paused: return nil
        case .running(let start, _, _), .onBreak(_, let start, _): since = start
        }
        let wholeSeconds = since.duration(to: now).components.seconds
        return since + .seconds(wholeSeconds + 1)
    }

    mutating func perform(_ action: Action, at now: ContinuousClock.Instant = .now) {
        switch (self, action) {
        case (.ready, .start), (.paused, .start), (.onBreak, .start):
            self = .running(since: now, previous: reading(at: now).total, controls: .readings)
        case (.running(let since, let previous, .readings), .choose):
            self = .running(since: since, previous: previous, controls: .choices)
        case (.running(let since, let previous, .choices), .chooseBreak):
            self = .running(
                since: since, previous: previous,
                controls: .picker(minutes: Self.breakStep, opened: now))
        case (
            .running(let since, let previous, .picker(_, let opened)), .setBreakMinutes(let minutes)
        ):
            guard (Self.breakStep...Self.maximumBreakMinutes).contains(minutes),
                minutes.isMultiple(of: Self.breakStep)
            else { return }
            self = .running(
                since: since, previous: previous,
                controls: .picker(minutes: minutes, opened: opened))
        case (.running(let since, let previous, _), .back):
            self = .running(since: since, previous: previous, controls: .readings)
        case (.running(_, _, .choices), .pause), (.running, .pauseImmediately):
            // Only the menu can skip the widget's choice.
            self = .paused(completedReading(at: now))
        case (.running(_, _, .picker(let minutes, _)), .takeBreak):
            self = .onBreak(completedReading(at: now), since: now, planned: .seconds(minutes * 60))
        default:
            // An action on another display may already have changed the controls.
            return
        }
    }
}

extension Duration {
    var roundedSeconds: Int64 { (self + .milliseconds(500)).components.seconds }

    var timerDisplay: String {
        let seconds = components.seconds
        return String(
            format: "%02lld:%02lld:%02lld", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }
}
