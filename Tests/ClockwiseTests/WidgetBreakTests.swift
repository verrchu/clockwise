import Foundation
import Testing

@testable import Clockwise

@MainActor
@Test func directWidgetPausePreservesWorkWithoutRecordingABreak() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let folder = TestFolder()
    defer { folder.remove() }
    let session = try await TimerSession(directory: folder.directory)
    let start = ContinuousClock.now
    session.addTask("Writing", at: start)
    defaults.set(false, forKey: WidgetBreaks.key)
    #expect(TimerStatus(session.timer, offerBreaksOnPause: false).action == "Pause")
    let action = try #require(session.timer.primaryAction)
    session.performWidgetAction(action, at: start + .milliseconds(1500), defaults: defaults)
    #expect(session.timer == .paused(.init(session: .seconds(2), total: .seconds(2))))
    #expect(session.breakDuration == nil)

    session.performWidgetAction(.start, at: start + .seconds(60), defaults: defaults)
    #expect(session.reading == .init(session: .zero, total: .seconds(2)))
    session.performWidgetAction(.choose, at: start + .seconds(75), defaults: defaults)
    #expect(await session.finish(at: start + .seconds(80)).value)
    let db = try folder.database()
    #expect(try db.strings("SELECT kind FROM sessions ORDER BY id") == ["work", "work"])
    #expect(try db.integers("SELECT elapsed_seconds FROM sessions ORDER BY id") == [2, 15])

    let reopened = try await TimerSession(directory: folder.directory)
    let saved = try #require(UserDefaults(suiteName: suite))
    #expect(reopened.reading == .init(session: .seconds(15), total: .seconds(17)))
    reopened.performWidgetAction(.start, at: start + .seconds(100), defaults: saved)
    reopened.performWidgetAction(.choose, at: start + .seconds(108), defaults: saved)
    #expect(reopened.timer == .paused(.init(session: .seconds(8), total: .seconds(25))))
    #expect(await reopened.finish().value)
}

@MainActor
@Test func disablingBreaksKeepsTheOpenChoicePickerAndBreakUsable() throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let session = TimerSession()
    let start = ContinuousClock.now
    session.addTask("Writing", at: start)
    func press(_ action: TimerState.Action, _ seconds: Int) {
        session.performWidgetAction(action, at: start + .seconds(seconds), defaults: defaults)
    }

    // With no saved setting, Pause offers both choices.
    press(.choose, 5)
    let choice = session.timer
    #expect(choice.isChoosing)
    defaults.set(false, forKey: WidgetBreaks.key)
    press(.choose, 6)  // Delayed action from another display.
    #expect(session.timer == choice)
    #expect(TimerStatus(choice, offerBreaksOnPause: false).action == "Choose Break or Pause")
    press(.chooseBreak, 7)
    press(.setBreakMinutes(30), 8)
    let picker = session.timer
    defaults.set(true, forKey: WidgetBreaks.key)
    defaults.set(false, forKey: WidgetBreaks.key)
    press(.choose, 9)
    #expect(session.timer == picker)
    #expect(TimerStatus(picker, offerBreaksOnPause: false).action == "Choose break duration")
    press(.takeBreak, 10)
    let active = session.timer
    #expect(active.plannedBreakDuration == .seconds(1800))
    defaults.set(true, forKey: WidgetBreaks.key)
    session.checkpoint(at: start + .seconds(20))
    defaults.set(false, forKey: WidgetBreaks.key)
    #expect(session.timer == active)
    #expect(session.breakDuration == .seconds(10))
    press(.start, 25)
    press(.choose, 30)
    #expect(session.timer == .paused(.init(session: .seconds(5), total: .seconds(15))))
}

@MainActor
@Test(arguments: [false, true])
func backHonorsTheNewSettingOnTheNextWidgetPause(fromPicker: Bool) throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let session = TimerSession()
    session.addTask("Writing")
    let running = session.timer
    session.performWidgetAction(.choose, defaults: defaults)
    if fromPicker { session.performWidgetAction(.chooseBreak, defaults: defaults) }
    defaults.set(false, forKey: WidgetBreaks.key)
    session.performWidgetAction(.back, defaults: defaults)
    #expect(session.timer == running)
    session.performWidgetAction(.choose, defaults: defaults)
    #expect(!session.timer.isRunning)
    session.performWidgetAction(.start, defaults: defaults)
    defaults.set(true, forKey: WidgetBreaks.key)
    session.performWidgetAction(.choose, defaults: defaults)
    #expect(session.timer.isChoosing)
    session.performWidgetAction(.pause, defaults: defaults)
    #expect(!session.timer.isRunning)
}
