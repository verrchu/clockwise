import Combine
import Foundation

func validatedName(_ draft: String, among names: [String]) -> String? {
    let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, !name.contains(where: \.isNewline),
        !names.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame })
    else { return nil }
    return name
}

/// Publish each task change and clock sample to the menu and every panel together.
@MainActor
final class TimerSession: ObservableObject {
    private struct Sample {
        var names: [String] = []
        var selected: String?
        // Only inactive tasks need a saved duration. The timer owns the selected task.
        var inactive: [String: Duration] = [:]
        var timer = TimerState.ready
        var now = ContinuousClock.now
    }

    @Published private var sample = Sample()
    private let panelChanged = PassthroughSubject<Void, Never>()
    private let workCommits = CurrentValueSubject<Int, Never>(0)
    private var committedWorkStart: ContinuousClock.Instant?
    private var updates: Task<Void, Never>?

    private let store: SessionStore?
    private let wallTime: () -> Date
    private var interval: SessionInterval?
    private var pending: [SessionEvent] = []
    private var writer: Task<Void, Never>?
    private var completion: Task<Bool, Never>?
    private var discarded = false
    private static let pendingLimit = 32
    @Published private(set) var acceptsChanges = true
    var retrySave: () -> Bool = { false }

    init() {
        store = nil
        wallTime = Date.init
    }

    convenience init(directory: URL, wallTime: @escaping () -> Date = Date.init) async throws {
        try await self.init(store: SessionStore(directory: directory), wallTime: wallTime)
    }

    init(store: SessionStore, wallTime: @escaping () -> Date = Date.init) async throws {
        var saved = try await store.restore()
        self.store = store
        self.wallTime = wallTime
        sample.names = saved.names
        if let name = saved.selected, let total = saved.totals.removeValue(forKey: name) {
            sample.selected = name
            sample.timer = .paused(.init(session: saved.lastSession, total: total))
        }
        sample.inactive = saved.totals
    }

    var timer: TimerState { sample.timer }
    var reading: TimerState.Reading { timer.reading(at: sample.now) }
    var breakDuration: Duration? { timer.breakStart?.duration(to: sample.now) }
    var tasks: [String] { sample.names }
    var selectedTask: String? { sample.selected }

    func total(for name: String) -> Duration {
        selectedTask == name ? reading.total : sample.inactive[name] ?? .zero
    }

    var firstSelection: some Publisher<String, Never> {
        $sample.compactMap(\.selected).first()
    }

    var panelChanges: some Publisher<Void, Never> { panelChanged }

    // Replay the latest revision even if a start or stop committed before the view subscribed.
    // Only transitions affect the calendar. A checkpoint leaves its one open row in place.
    var workHistoryChanges: some Publisher<Int, Never> { workCommits }

    func workHistory(in range: Range<Date>) async throws -> [WorkSession] {
        try Task.checkCancellation()
        guard let store else { return [] }
        let revision = workCommits.value
        let time = wallTime()
        var rows = try await store.workHistory(
            in: range, at: time, liveSince: committedWorkStart)
        try Task.checkCancellation()
        guard revision == workCommits.value else { throw CancellationError() }
        if let start = committedWorkStart, let index = rows.lastIndex(where: { $0.end == nil }) {
            rows[index].liveSince = start
        }
        return rows
    }

    func validatedTaskName(_ draft: String) -> String? {
        validatedName(draft, among: tasks)
    }

    /// True means accepted for tracking. Only a completed write makes the change durable.
    @discardableResult
    func addTask(_ draft: String, at now: ContinuousClock.Instant = .now) -> Bool {
        guard acceptsChanges, let name = validatedTaskName(draft) else { return false }
        switchTask(to: name, at: now)
        return true
    }

    func addIdleTask(_ draft: String) -> Bool {
        guard acceptsChanges, let name = validatedTaskName(draft) else { return false }
        enqueue(.addTask(name))
        var next = sample
        next.names.append(name)
        next.inactive[name] = .zero
        // Publish the row without resampling or rescheduling the work or break clock.
        sample = next
        return true
    }

    func selectTask(_ name: String, at now: ContinuousClock.Instant = .now) {
        guard acceptsChanges else { return }
        if name == selectedTask {
            // A delayed Play must leave an already-running session alone.
            perform(.start, at: now)
        } else if sample.inactive[name] != nil {
            switchTask(to: name, at: now)
        }
    }

    private func switchTask(to name: String, at now: ContinuousClock.Instant) {
        var next = sample
        if let old = selectedTask {
            next.inactive[old] = timer.completedReading(at: now).total
        }
        let previous = next.inactive.removeValue(forKey: name)
        if previous == nil { next.names.append(name) }
        next.selected = name
        next.timer = .running(since: now, previous: previous ?? .zero, controls: .readings)
        transition(to: next.timer, task: name, creatingTask: previous == nil, at: now)
        publish(next, at: now)
    }

    func perform(_ action: TimerState.Action, at now: ContinuousClock.Instant = .now) {
        guard acceptsChanges, let selectedTask else { return }
        var next = sample
        next.timer.perform(action, at: now)
        guard next.timer != timer else { return }
        // Opening, adjusting or dismissing the controls leaves the same work clock running.
        let keepTick = timer.isRunning && next.timer.isRunning
        if !keepTick {
            transition(to: next.timer, task: selectedTask, creatingTask: false, at: now)
        }
        publish(next, at: now, keepTick: keepTick)
    }

    private func transition(
        to next: TimerState, task: String, creatingTask: Bool,
        at now: ContinuousClock.Instant
    ) {
        let planned = next.plannedBreakDuration?.components.seconds
        let start =
            next.isRunning || planned != nil
            ? SessionInterval(task: task, since: now, plannedSeconds: planned)
            : nil
        enqueue(
            .transition(
                from: interval, to: start, creatingTask: creatingTask, at: now,
                date: wallTime()))
        interval = start
    }

    func checkpoint(at now: ContinuousClock.Instant) {
        guard completion == nil, let interval, now >= sample.now else { return }
        enqueue(.checkpoint(interval, at: now, date: wallTime()))
        sample.now = now
    }

    /// Stop accepting input immediately. Repeated Quit requests share the same final write.
    func finish(at now: ContinuousClock.Instant = .now) -> Task<Bool, Never> {
        if let completion { return completion }
        var final: Sample?
        if !discarded, let interval {
            var next = sample
            next.timer = .paused(timer.completedReading(at: now))
            transition(to: next.timer, task: interval.task, creatingTask: false, at: now)
            final = next
        }
        let completion = Task {
            let saved = await flush()
            await store?.close()
            return saved
        }
        self.completion = completion
        acceptsChanges = false
        if let final {
            publish(final, at: now)
        } else {
            updates?.cancel()
        }
        return completion
    }

    func flush() async -> Bool {
        await writer?.value
        return !discarded
    }

    // Only the waiting tail can be superseded. The in-flight event and all user actions
    // keep their original order and times. Reserve room for a final tick and Quit at capacity.
    private func enqueue(_ event: SessionEvent) {
        guard let store else { return }
        if case .checkpoint(let interval, _, _) = event,
            case .checkpoint(let last, _, _) = pending.last, last.token == interval.token
        {
            pending[pending.count - 1] = event
        } else {
            pending.append(event)
        }
        if pending.count >= Self.pendingLimit && acceptsChanges { acceptsChanges = false }
        if writer == nil { writer = Task { await drain(store) } }
    }

    // A display tick can be cancelled on a switch. This single consumer lives independently
    // and never publishes an older sample over the live timer.
    private func drain(_ store: SessionStore) async {
        defer { writer = nil }
        while !pending.isEmpty {
            let event = pending.removeFirst()
            if !acceptsChanges && completion == nil && pending.count < Self.pendingLimit {
                acceptsChanges = true
            }
            while true {
                do {
                    try await store.apply(event)
                    if case .transition(_, let next, _, _, _) = event {
                        committedWorkStart = next?.plannedSeconds == nil ? next?.since : nil
                        workCommits.value += 1
                    }
                    break
                } catch {
                    if retrySave() { continue }
                    discarded = true
                    pending.removeAll()
                    _ = finish()
                    return
                }
            }
        }
    }

    private func publish(_ state: Sample, at now: ContinuousClock.Instant, keepTick: Bool = false) {
        var next = state
        next.now = now
        let resize = next.selected != selectedTask || next.timer.breakStart != timer.breakStart
        sample = next
        // Resizing a panel immediately lays out its SwiftUI view. The new sample must be
        // readable first, otherwise the picker can remain visible until the next tick.
        if resize { panelChanged.send() }
        if keepTick { return }
        updates?.cancel()
        guard next.timer.nextDisplayChange(after: now) != nil else { return }
        updates = Task { [weak self] in
            var tick = now
            while let deadline = self?.timer.nextDisplayChange(after: tick) {
                do {
                    try await Task.sleep(until: deadline, clock: .continuous)
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                tick = .now
                self?.checkpoint(at: tick)
            }
        }
    }

    deinit {
        updates?.cancel()
    }
}
