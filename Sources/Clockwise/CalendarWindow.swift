import SwiftUI

final class CalendarWindow: NSWindow {
    let navigation = CalendarNavigation()
    private let history: CalendarHistorySource

    private static func minimumSize(in area: NSRect) -> NSSize {
        NSSize(width: min(970, area.width), height: min(632, area.height))
    }

    init(visibleFrame: NSRect, session: TimerSession? = nil) {
        history = CalendarHistorySource(navigation: navigation, session: session)
        let minimum = Self.minimumSize(in: visibleFrame)
        let size = NSSize(
            width: max(minimum.width, min(1170, visibleFrame.width - 36)),
            height: max(minimum.height, min(736, visibleFrame.height - 40)))
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isRestorable = false
        title = "\(Bundle.main.appName) — Calendar"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        appearance = NSAppearance(named: .darkAqua)
        isOpaque = false
        backgroundColor = .clear
        collectionBehavior = [.moveToActiveSpace]
        let view = NSHostingView(
            rootView: CalendarBoard(navigation: navigation, source: history)
                .environment(\.appearsActive, true)
                .ignoresSafeArea())
        view.sizingOptions = []
        // A root hosting view resets the window minimum when SwiftUI lays out the calendar.
        let container = NSView(frame: NSRect(origin: .zero, size: size))
        view.frame = container.bounds
        view.autoresizingMask = [.width, .height]
        container.addSubview(view)
        contentView = container
        setContentSize(size)
        minSize = minimum
        setFrameOrigin(
            NSPoint(
                x: floor(visibleFrame.midX - frame.width / 2),
                y: floor(visibleFrame.midY - frame.height / 2)))
        NotificationCenter.default.addObserver(
            self, selector: #selector(visibilityChanged),
            name: NSWindow.didChangeOcclusionStateNotification, object: self)
    }

    @objc private func visibilityChanged() {
        history.setVisible(occlusionState.contains(.visible))
    }

    // The saved display may be smaller or disconnected when the window opens again.
    func fitToScreen() {
        guard !isVisible, let area = (screen ?? NSScreen.main)?.visibleFrame else { return }
        minSize = Self.minimumSize(in: area)
        let fitted = Self.fittedFrame(frame, in: area)
        if fitted != frame { setFrame(fitted, display: false) }
    }

    static func fittedFrame(_ proposed: NSRect, in area: NSRect) -> NSRect {
        let minimum = minimumSize(in: area)
        let width = min(area.width, max(minimum.width, proposed.width))
        let height = min(area.height, max(minimum.height, proposed.height))
        return NSRect(
            x: max(area.minX, min(proposed.minX, area.maxX - width)),
            y: max(area.minY, min(proposed.minY, area.maxY - height)),
            width: width, height: height)
    }

    override func cancelOperation(_ sender: Any?) { performClose(nil) }

    // Keep calendar shortcuts inside this window.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if modifiers == .command, let key = event.charactersIgnoringModifiers?.lowercased() {
            if let number = Int(key), let mode = CalendarMode(rawValue: number - 1) {
                navigation.mode = mode
                return true
            }
            if key == "t" {
                navigation.today()
                return true
            }
            if key == "w" {
                performClose(nil)
                return true
            }
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if modifiers.isEmpty, event.specialKey == .leftArrow || event.specialKey == .rightArrow {
            navigation.step(event.specialKey == .leftArrow ? -1 : 1)
        } else {
            super.keyDown(with: event)
        }
    }
}
