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
        // Only inactive tasks need a saved duration. The stopwatch owns the selected task.
        var inactive: [String: Duration] = [:]
        var timer = Stopwatch.ready
        var now = ContinuousClock.now
    }

    @Published private var sample = Sample()
    private let breakChanged = PassthroughSubject<Void, Never>()
    private var updates: Task<Void, Never>?
    private var store: SessionStore?
    private let wallTime: () -> Date
    private var saving = false
    var retrySave: () -> Bool = { false }

    init() {
        wallTime = Date.init
    }

    init(directory: URL, wallTime: @escaping () -> Date = Date.init) throws {
        let store = try SessionStore(directory: directory)
        var saved = try store.restore()
        self.store = store
        self.wallTime = wallTime
        sample.names = saved.names
        if let name = saved.selected, let total = saved.totals.removeValue(forKey: name) {
            sample.selected = name
            sample.timer = .paused(.init(session: saved.lastSession, total: total))
        }
        sample.inactive = saved.totals
    }

    var timer: Stopwatch { sample.timer }
    var reading: Stopwatch.Reading { timer.reading(at: sample.now) }
    var breakDuration: Duration? { timer.breakStart?.duration(to: sample.now) }
    var tasks: [String] { sample.names }
    var selectedTask: String? { sample.selected }

    func total(for name: String) -> Duration {
        selectedTask == name ? reading.total : sample.inactive[name] ?? .zero
    }

    var firstSelection: some Publisher<String, Never> {
        $sample.compactMap(\.selected).first()
    }

    var breakChanges: some Publisher<Void, Never> { breakChanged }

    func validatedTaskName(_ draft: String) -> String? {
        validatedName(draft, among: tasks)
    }

    @discardableResult
    func addTask(_ draft: String, at now: ContinuousClock.Instant = .now) -> Bool {
        guard let name = validatedTaskName(draft) else { return false }
        return switchTask(to: name, at: now)
    }

    func addIdleTask(_ draft: String) -> Bool {
        guard let name = validatedTaskName(draft) else { return false }
        guard persist({ store, _ in try store.addTask(name) }) else { return false }
        var next = sample
        next.names.append(name)
        next.inactive[name] = .zero
        // Publish the row without resampling or rescheduling the work or break clock.
        sample = next
        return true
    }

    func selectTask(_ name: String, at now: ContinuousClock.Instant = .now) {
        if name == selectedTask {
            // A delayed Play must leave an already-running session alone.
            perform(.start, at: now)
        } else if sample.inactive[name] != nil {
            switchTask(to: name, at: now)
        }
    }

    @discardableResult
    private func switchTask(to name: String, at now: ContinuousClock.Instant) -> Bool {
        var next = sample
        if let old = selectedTask {
            next.inactive[old] = timer.completedReading(at: now).total
        }
        let previous = next.inactive.removeValue(forKey: name)
        if previous == nil { next.names.append(name) }
        next.selected = name
        next.timer = .running(since: now, previous: previous ?? .zero, controls: .readings)
        guard transition(to: next.timer, task: name, creatingTask: previous == nil, at: now)
        else { return false }
        publish(next, at: now)
        return true
    }

    func perform(_ action: Stopwatch.Action, at now: ContinuousClock.Instant = .now) {
        guard let selectedTask else { return }
        var next = sample
        next.timer.perform(action, at: now)
        guard next.timer != timer else { return }
        // Opening, adjusting or dismissing the controls leaves the same work clock running.
        let keepTick = timer.isRunning && next.timer.isRunning
        guard keepTick || transition(to: next.timer, task: selectedTask, creatingTask: false, at: now)
        else { return }
        publish(next, at: now, keepTick: keepTick)
    }

    private func transition(to next: Stopwatch, task: String, creatingTask: Bool,
                            at now: ContinuousClock.Instant) -> Bool {
        persist { store, date in
            try store.transition(from: timer, to: next, task: task, creatingTask: creatingTask,
                                 at: now, date: date)
        }
    }

    func checkpoint(at now: ContinuousClock.Instant) {
        guard persist({ try $0.save(timer, at: now, date: $1, ending: false) }) else { return }
        sample.now = now
    }

    func finish(at now: ContinuousClock.Instant = .now) -> Bool {
        guard persist({ try $0.save(timer, at: now, date: $1, ending: true) }) else { return false }
        updates?.cancel()
        store = nil
        return true
    }

    // Publish only committed changes. A retry in a modal alert must reuse the same instant
    // and prevent a nested tick or quit request from changing the session underneath it.
    private func persist(_ write: (SessionStore, Date) throws -> Void) -> Bool {
        guard let store else { return true }
        guard !saving else { return false }
        saving = true
        defer { saving = false }
        let date = wallTime()
        while true {
            do {
                try write(store, date)
                return true
            } catch {
                if !retrySave() { return false }
            }
        }
    }

    private func publish(_ state: Sample, at now: ContinuousClock.Instant, keepTick: Bool = false) {
        var next = state
        next.now = now
        let previousBreak = timer.breakStart
        sample = next
        // Resizing a panel immediately lays out its SwiftUI view. The new sample must be
        // readable first, otherwise the picker can remain visible until the next tick.
        if previousBreak != timer.breakStart { breakChanged.send() }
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
