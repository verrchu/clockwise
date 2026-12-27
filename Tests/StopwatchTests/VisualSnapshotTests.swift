import SnapshotTesting
import SwiftUI
import Testing

@testable import Stopwatch

@MainActor
struct VisualSnapshotTests {
    // Future ticks stay asleep while we publish fixed readings by hand.
    private let start = ContinuousClock.now + .seconds(60)

    @Test func widgetLongTitle() throws {
        let session = TimerSession()
        let name = "Prepare the quarterly product review for the engineering team in Berlin"
        session.addTask(name, at: start)
        // Distinct readings also catch accidentally showing the same time in both columns.
        session.perform(.pauseImmediately, at: start + .seconds(2712))
        session.perform(.start, at: start + .seconds(3000))
        session.checkpoint(at: start + .seconds(3900))
        try snapshot("widget-long-title", widget(session))
    }

    @Test func widgetBreak() throws {
        let session = TimerSession()
        session.addTask("Writing", at: start)
        let pause = start + .seconds(600)
        session.perform(.choose, at: pause)
        session.perform(.chooseBreak, at: pause)
        session.perform(.setBreakMinutes(20), at: pause)
        session.perform(.takeBreak, at: pause)
        session.checkpoint(at: pause + .seconds(600))
        try snapshot("widget-break", widget(session))
    }

    private func widget(_ session: TimerSession) throws -> some View {
        // WallClock reads the system's local hour. Always give it 09:20 in that zone.
        let local = try #require(
            Calendar(identifier: .gregorian).date(
                from: DateComponents(year: 2026, month: 3, day: 5, hour: 9, minute: 20)))
        let clock = WallClock(now: { local })
        // Keep only the stationary panel. The separate cup's animated steam uses real time.
        return TimerView(session: session, clock: clock)
            .frame(width: TimerView.size.width, height: TimerView.size.height)
    }

    @Test func taskMenu() throws {
        let session = TimerSession()
        #expect(session.addIdleTask("Reading"))
        session.addTask("Writing", at: start)
        session.checkpoint(at: start + .seconds(1350))
        let menu = TaskMenuView(
            session: session, showMainWindow: {}, showSettings: {}, dismiss: {})
        try snapshot("task-menu", menu)
    }

    @Test func overlappingSessions() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .gmt
        let day = Date(timeIntervalSinceReferenceDate: 0)
        let morning = day.addingTimeInterval(9 * 3600)
        let now = morning.addingTimeInterval(2 * 3600)
        let sessions = [
            WorkSession(
                id: 1, taskID: 1, name: "Writing", start: morning,
                end: morning.addingTimeInterval(5400), elapsedSeconds: 5400),
            WorkSession(
                id: 2, taskID: 2, name: "Reading", start: morning.addingTimeInterval(900),
                end: morning.addingTimeInterval(3600), elapsedSeconds: 2700),
            WorkSession(
                id: 3, taskID: 3, name: "Editing", start: morning.addingTimeInterval(3600),
                end: nil, elapsedSeconds: nil),
        ]
        let blocks = TimelineBlock.arrange(sessions, on: day, calendar: calendar, now: now)
        let hour: CGFloat = 96
        let timeline = TimelineWork(blocks: blocks, calendar: calendar, now: now)
            .frame(width: 520, height: 24 * hour)
            .offset(y: -9 * hour)
            .frame(height: 2 * hour, alignment: .top)
            .clipped()
        try snapshot("overlapping-sessions", timeline, background: Color(white: 0.12))
    }

    private func snapshot(
        _ name: String, _ view: some View, background: Color = .black, line: UInt = #line
    ) throws {
        // ImageRenderer drops the content of glass views. An offscreen host renders the
        // controls without a window or a desktop capture. Black matches the backing that
        // the widget and menu draw when Reduce Transparency is on.
        let host = NSHostingView(
            rootView:
                view
                .background(background)
                .environment(\.colorScheme, .dark)
                .environment(\.layoutDirection, .leftToRight)
                .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                .environment(\.timeZone, .gmt)
                .environment(\.displayScale, 1))
        host.setFrameSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let srgb = try #require(bitmap.converting(to: .sRGB, renderingIntent: .default))
        let image = NSImage(cgImage: try #require(srgb.cgImage), size: host.bounds.size)
        let record = ProcessInfo.processInfo.environment["STOPWATCH_RECORD_SNAPSHOT"] == name
        assertSnapshot(
            of: image, as: comparison(for: name), named: "dark",
            record: record ? .all : .never, testName: name, line: line)
    }

    private func comparison(for name: String) -> Snapshotting<NSImage, NSImage> {
        var strategy = Snapshotting<NSImage, NSImage>.image
        let compare = strategy.diffing.diffV2
        strategy.diffing.diffV2 = { baseline, actual in
            guard let failure = compare(baseline, actual) else { return nil }
            // SnapshotTesting attaches diffs in Xcode. Forward its PNGs to swift test too.
            for case .data(let png, let file) in failure.1 {
                Attachment.record(png, named: "\(name)-\(file)")
            }
            return failure
        }
        return strategy
    }
}
