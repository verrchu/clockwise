import SwiftUI

final class CalendarWindow: NSWindow {
    let navigation = CalendarNavigation()

    init(visibleFrame: NSRect) {
        let minimum = NSSize(
            width: min(970, visibleFrame.width), height: min(632, visibleFrame.height))
        let size = NSSize(
            width: max(minimum.width, min(1170, visibleFrame.width - 36)),
            height: max(minimum.height, min(736, visibleFrame.height - 40)))
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        title = "Stopwatch — Calendar Demo"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(srgbRed: 0.118, green: 0.118, blue: 0.122, alpha: 1)
        collectionBehavior = [.moveToActiveSpace]
        let view = NSHostingView(
            rootView: CalendarBoard(navigation: navigation)
                .environment(\.appearsActive, true)
                .ignoresSafeArea())
        view.sizingOptions = []
        contentView = view
        setContentSize(size)
        minSize = minimum
        setFrameOrigin(
            NSPoint(
                x: floor(visibleFrame.midX - frame.width / 2),
                y: floor(visibleFrame.midY - frame.height / 2)))
    }

    override func cancelOperation(_ sender: Any?) { performClose(nil) }

    // Keep shortcuts inside this window. The task editor uses the app's editing menu.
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
