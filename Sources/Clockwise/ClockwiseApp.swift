import AppKit

@main
@MainActor
final class ClockwiseApp: NSObject, NSApplicationDelegate {
    private var session: TimerSession?
    private let clock = WallClock()
    private var menu: TimerMenu?
    private var panels: [DisplayID: TimerPanel] = [:]
    private var statusItem: NSStatusItem?
    private var startup: Task<Void, Never>?
    private var quitting = false
    private(set) var showMainWindowWhenReady: Bool

    init(defaults: UserDefaults = .standard) {
        showMainWindowWhenReady = defaults.object(forKey: SettingsView.launchKey) as? Bool ?? true
        super.init()
    }

    static func main() {
        let app = NSApplication.shared
        let delegate = ClockwiseApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        startup = Task { [self] in
            do {
                let session = try await TimerSession(store: SessionStore())
                self.session = session
                guard !quitting else { return }
                session.retrySave = { [weak self] in self?.retrySave() ?? false }
                let menu = TimerMenu(session: session)
                self.menu = menu
                statusItem = menu.install()
                updatePanels()
                if showMainWindowWhenReady { menu.showMainWindow() }
            } catch {
                guard !quitting else { return }
                showOpenError(error as? StorageError ?? .unavailable)
                requestQuit()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // Settings or a minimized calendar can make hasVisibleWindows true. Only an
        // explicit reopen request should bring back a window closed with Command-W.
        guard !quitting else { return false }
        if let menu {
            menu.showMainWindow()
        } else {
            // A Dock click during database startup takes precedence over a quiet launch.
            showMainWindowWhenReady = true
        }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !quitting else { return .terminateLater }
        quitting = true
        // Capture the time in the delegate callback, before yielding to the run loop.
        let finish = session?.finish()
        Task {
            await startup?.value
            let final = finish ?? session?.finish()
            _ = await final?.value
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    private func requestQuit() {
        // Leave the startup or save task before AppKit enters its termination run loop.
        RunLoop.main.perform { [weak self] in
            MainActor.assumeIsolated {
                if self?.quitting == false { NSApp.terminate(nil) }
            }
        }
    }

    private func showOpenError(_ error: StorageError) {
        let name = Bundle.main.appName
        let alert = NSAlert()
        alert.messageText = "\(name) can’t open your tasks"
        alert.informativeText =
            switch error {
            case .inUse:
                "Another copy is using the database. Quit that copy before opening this one."
            case .linked:
                "The database has multiple hard links. Quit any other copy of \(name), then "
                    + "use an independent copy of the database in Application Support."
            case .newerVersion:
                "This database needs a newer version of \(name). Update the app to open your tasks."
            case .damaged:
                "The database appears damaged or incompatible. Keep the original file and "
                    + "restore a known good backup before reopening \(name)."
            case .unavailable:
                "Check free space and read and write access to "
                    + "~/Library/Application Support/\(SessionStore.directoryName)/ "
                    + "before reopening \(name)."
            }
        alert.addButton(withTitle: "Quit")
        NSApp.activate()
        alert.runModal()
    }

    private func retrySave() -> Bool {
        let alert = NSAlert()
        alert.messageText = "\(Bundle.main.appName) can’t save changes"
        alert.informativeText =
            "Check free space and write access to Application Support, then retry. "
            + "Quitting discards changes since the last successful save."
        alert.addButton(withTitle: "Retry")
        alert.addButton(withTitle: "Quit Without Saving")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { return true }
        requestQuit()
        return false
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        updatePanels()
    }

    private func updatePanels() {
        guard !quitting, let session else { return }
        let displays = DisplayID.visibleFrames()
        for id in panels.keys where displays[id] == nil {
            panels.removeValue(forKey: id)?.close()
        }
        for (id, visibleFrame) in displays {
            if let panel = panels[id] {
                panel.updateVisibleFrame(visibleFrame)
            } else {
                let panel = TimerPanel(
                    session: session, clock: clock, display: id,
                    visibleFrame: visibleFrame)
                panels[id] = panel
                panel.orderFront(nil)
            }
        }
    }
}
