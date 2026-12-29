import SwiftUI

@MainActor
final class TimerMenu: NSObject, NSPopoverDelegate {
    private let name = Bundle.main.appName
    private let session: TimerSession
    let icon: NSImage
    let popover = NSPopover()
    private(set) var calendarWindow: CalendarWindow?
    private(set) var settingsWindow: SettingsWindow?

    init(session: TimerSession) {
        self.session = session
        icon = MenuBarIcon.image(accessibilityDescription: name)
        super.init()
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        // Extend the backing through the arrow while controls stay in the safe area.
        popover.hasFullSizeContent = true
        popover.animates = false
        popover.delegate = self
    }

    func install() -> NSStatusItem {
        let main = mainMenu()
        NSApp.mainMenu = main
        NSApp.windowsMenu = main.item(withTitle: "Window")?.submenu
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = icon
        item.button?.toolTip = name
        item.button?.setAccessibilityLabel(name)
        item.button?.target = self
        item.button?.action = #selector(toggle(_:))
        return item
    }

    func mainMenu() -> NSMenu {
        let main = NSMenu()
        let app = NSMenu(title: name)
        main.addItem(withTitle: name, action: nil, keyEquivalent: "").submenu = app
        app.addItem(
            withTitle: "About \(name)",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
            .target = self
        app.addItem(.separator())
        app.addItem(
            withTitle: "Hide \(name)", action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h")
        app.addItem(
            withTitle: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h"
        )
        .keyEquivalentModifierMask = [.option, .command]
        app.addItem(
            withTitle: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(
            withTitle: "Quit \(name)", action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")

        let file = NSMenu(title: "File")
        main.addItem(withTitle: "File", action: nil, keyEquivalent: "").submenu = file
        file.addItem(
            withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w")

        let edit = NSMenu(title: "Edit")
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(
            withTitle: "Select All", action: #selector(NSText.selectAll(_:)),
            keyEquivalent: "a")

        let window = NSMenu(title: "Window")
        main.addItem(withTitle: "Window", action: nil, keyEquivalent: "").submenu = window
        window.addItem(
            withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m")
        window.addItem(
            withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(.separator())
        window.addItem(
            withTitle: "Show Main Window", action: #selector(showMainWindow), keyEquivalent: ""
        )
        .target = self
        window.addItem(
            withTitle: "Bring All to Front",
            action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        return main
    }

    @objc func toggle(_ button: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
            return
        }

        let menu = TaskMenuView(
            session: session,
            showMainWindow: { [weak self] in self?.showMainWindow() },
            showSettings: { [weak self] in self?.showSettings() },
            dismiss: { [weak self] in self?.popover.performClose(nil) })
        let host = NSHostingController(rootView: menu)
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        popover.contentSize = host.view.fittingSize
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        // The timer floats in the same corner. Keep its menu above it and ready for typing.
        host.view.window?.level = .popUpMenu
        host.view.window?.makeKey()
    }

    @objc func showMainWindow() {
        if calendarWindow == nil,
            let screen = popover.contentViewController?.view.window?.screen ?? NSScreen.main
        {
            let window = CalendarWindow(visibleFrame: screen.visibleFrame, session: session)
            window.setFrameAutosaveName("StopwatchMainWindow")
            calendarWindow = window
        }
        if let calendarWindow {
            calendarWindow.fitToScreen()
            present(calendarWindow)
        }
    }

    @objc func showSettings() {
        if settingsWindow == nil { settingsWindow = SettingsWindow() }
        if let settingsWindow { present(settingsWindow) }
    }

    // Keep both windows after closing so reopening preserves the calendar selection.
    private func present(_ window: NSWindow) {
        popover.performClose(nil)
        if NSApp.isHidden { NSApp.unhide(nil) }
        if window.isMiniaturized { window.deminiaturize(nil) }
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(window.frame) }) {
            window.center()
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        // Drop the draft and stop observing ticks while the menu is closed.
        popover.contentViewController = nil
    }
}
