import AppKit

@main
@MainActor
final class StopwatchApp: NSObject, NSApplicationDelegate {
    private var session: TimerSession?
    private let clock = WallClock()
    private var menu: TimerMenu?
    private var panels: [DisplayID: TimerPanel] = [:]
    private var statusItem: NSStatusItem?
    private var discardChanges = false

    static func main() {
        let app = NSApplication.shared
        let delegate = StopwatchApp()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let directory = URL.applicationSupportDirectory
                .appending(component: "com.github.verrchu.stopwatch", directoryHint: .isDirectory)
            let session = try TimerSession(directory: directory)
            session.retrySave = { [weak self] in self?.retrySave() ?? false }
            self.session = session
            menu = TimerMenu(session: session)
            statusItem = menu?.install()
            updatePanels()
        } catch {
            showOpenError(error as? StorageError ?? .unavailable)
            NSApp.terminate(nil)
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !discardChanges, let session else { return .terminateNow }
        return session.finish() || discardChanges ? .terminateNow : .terminateCancel
    }

    private func showOpenError(_ error: StorageError) {
        let alert = NSAlert()
        alert.messageText = "Stopwatch can’t open your tasks"
        alert.informativeText = switch error {
        case .inUse:
            "Another copy is using the database. Quit that copy before opening this one."
        case .linked:
            "The database has multiple hard links. Quit any other copy of Stopwatch, then " +
            "use an independent copy of the database in Application Support."
        case .newerVersion:
            "This database needs a newer version of Stopwatch. Update the app to open your tasks."
        case .damaged:
            "The database appears damaged or incompatible. Keep the original file and " +
            "restore a known good backup before reopening Stopwatch."
        case .unavailable:
            "Check free space and read and write access to " +
            "~/Library/Application Support/com.github.verrchu.stopwatch/ before reopening Stopwatch."
        }
        alert.addButton(withTitle: "Quit")
        NSApp.activate()
        alert.runModal()
    }

    private func retrySave() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Stopwatch can’t save changes"
        alert.informativeText = "Check free space and write access to Application Support, then retry. " +
            "Quitting discards changes since the last successful save."
        alert.addButton(withTitle: "Retry")
        alert.addButton(withTitle: "Quit Without Saving")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { return true }
        discardChanges = true
        Task { NSApp.terminate(nil) }
        return false
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        updatePanels()
    }

    private func updatePanels() {
        guard let session else { return }
        let displays = DisplayID.visibleFrames()
        for id in panels.keys where displays[id] == nil {
            panels.removeValue(forKey: id)?.close()
        }
        for (id, visibleFrame) in displays {
            if let panel = panels[id] {
                panel.updateVisibleFrame(visibleFrame)
            } else {
                let panel = TimerPanel(session: session, clock: clock, display: id,
                                       visibleFrame: visibleFrame)
                panels[id] = panel
                panel.orderFront(nil)
            }
        }
    }
}
