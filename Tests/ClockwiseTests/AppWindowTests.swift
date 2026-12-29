import AppKit
import Testing

@testable import Clockwise

@Test func appNameComesFromTheBundleInsteadOfTheExecutable() throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).app")
    let contents = directory.appending(path: "Contents")
    try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let info = try PropertyListSerialization.data(
        fromPropertyList: ["CFBundleDisplayName": "Example Timer", "CFBundleExecutable": "Timer"],
        format: .xml, options: 0)
    try info.write(to: contents.appending(path: "Info.plist"))
    let bundle = try #require(Bundle(url: directory))
    #expect(bundle.appName == "Example Timer")
}

@MainActor
@Test func restoredCalendarUsesValidGeometryWhenDisplaysChange() {
    let display = NSRect(x: -1600, y: 30, width: 1600, height: 900)
    let saved = NSRect(x: -1450, y: 65, width: 1140, height: 760)
    #expect(CalendarWindow.fittedFrame(saved, in: display) == saved)
    let smaller = NSRect(x: 0, y: 30, width: 870, height: 600)
    #expect(CalendarWindow.fittedFrame(saved, in: smaller) == smaller)
    let clipped = NSRect(x: 40, y: 95, width: 1000, height: 700)
    let adjusted = CalendarWindow.fittedFrame(clipped, in: display)
    #expect(display.contains(adjusted))
    #expect(adjusted.size == clipped.size)
}

@MainActor
@Test func mainWindowLaunchIsOptOutAndIndependentOfTheWidgetPreference() throws {
    let suite = "ClockwiseLaunchTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }

    let first = ClockwiseApp(defaults: defaults)
    #expect(first.showMainWindowWhenReady)
    defaults.set(false, forKey: WidgetBreaks.key)
    #expect(ClockwiseApp(defaults: defaults).showMainWindowWhenReady)
    defaults.set(false, forKey: SettingsView.launchKey)
    #expect(first.showMainWindowWhenReady)
    defaults.set(true, forKey: WidgetBreaks.key)
    let next = ClockwiseApp(defaults: defaults)
    #expect(!next.showMainWindowWhenReady)

    // A reopen before storage is ready requests one main window. The user's next
    // normal launch must still honor their original choice.
    for visible in [false, true, false] {
        #expect(!next.applicationShouldHandleReopen(.shared, hasVisibleWindows: visible))
        #expect(next.showMainWindowWhenReady)
    }
    #expect(!next.applicationShouldTerminateAfterLastWindowClosed(.shared))
    #expect(!ClockwiseApp(defaults: defaults).showMainWindowWhenReady)
    defaults.set(false, forKey: WidgetBreaks.key)
    defaults.set(true, forKey: SettingsView.launchKey)
    #expect(ClockwiseApp(defaults: defaults).showMainWindowWhenReady)
    #expect(!defaults.bool(forKey: WidgetBreaks.key))
}

@MainActor
@Test func menusExposeTheSameWindowOwnerAndStandardCommands() throws {
    let owner = TimerMenu(session: TimerSession())
    let main = owner.mainMenu()
    let app = try #require(main.items.first?.submenu)
    let name = Bundle.main.appName
    #expect(app.title == name)
    for action in ["About", "Hide", "Quit"] {
        #expect(app.item(withTitle: "\(action) \(name)") != nil)
    }
    let settings = try #require(app.item(withTitle: "Settings…"))
    #expect(settings.target === owner)
    #expect(settings.action == #selector(TimerMenu.showSettings))
    #expect(settings.keyEquivalent == ",")
    #expect(settings.keyEquivalentModifierMask == .command)

    let window = try #require(main.item(withTitle: "Window")?.submenu)
    let show = try #require(window.item(withTitle: "Show Main Window"))
    #expect(show.target === owner)
    #expect(show.action == #selector(TimerMenu.showMainWindow))
    #expect(owner.calendarWindow == nil)
    #expect(owner.settingsWindow == nil)

    let file = try #require(main.item(withTitle: "File")?.submenu)
    for (menu, key, action) in [
        (app, "q", #selector(NSApplication.terminate(_:))),
        (app, "h", #selector(NSApplication.hide(_:))),
        (file, "w", #selector(NSWindow.performClose(_:))),
        (window, "m", #selector(NSWindow.performMiniaturize(_:))),
    ] {
        let item = try #require(
            menu.items.first { $0.keyEquivalent == key && $0.keyEquivalentModifierMask == .command }
        )
        #expect(item.action == action)
        #expect(item.target == nil)
    }
}
