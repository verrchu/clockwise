import Combine
import SwiftUI

private final class TimerHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

enum DisplayID: Hashable {
    case direct(CGDirectDisplayID)
    case other(ObjectIdentifier)

    @MainActor
    static func visibleFrames() -> [DisplayID: NSRect] {
        var frames: [DisplayID: NSRect] = [:]
        for screen in NSScreen.screens {
            let id = screen.cgDirectDisplayID.map(Self.direct) ?? .other(ObjectIdentifier(screen))
            frames[id] = screen.visibleFrame
        }
        return frames
    }
}

struct TimerPlacement {
    var visibleFrame: NSRect
    // Keep an inset in screen points so moving a display does not move its timer within it.
    private var inset = NSPoint(x: 16, y: 16)
    // The part above the resting panel is temporary, even if dragged while open.
    private var lift: CGFloat = 0

    init(visibleFrame: NSRect) {
        self.visibleFrame = visibleFrame
    }

    func origin(for size: NSSize) -> NSPoint {
        let proposed = NSPoint(
            x: visibleFrame.maxX - size.width - inset.x,
            y: visibleFrame.maxY - size.height - inset.y + lift
        )
        return clamped(proposed, for: size)
    }

    @discardableResult
    mutating func move(to frame: NSRect) -> NSPoint {
        // Remember the visible position after a drag, even if the pointer went past the Dock.
        let origin = clamped(frame.origin, for: frame.size)
        inset.x = visibleFrame.maxX - (origin.x + frame.width)
        inset.y = visibleFrame.maxY - (origin.y + frame.height) + lift
        return origin
    }

    func growsUp(from frame: CGRect, by extra: CGFloat) -> Bool {
        // Keep the same edge anchored when reversing an unfinished transition.
        if frame.height > TimerView.size.height { return lift > 0 }
        return frame.maxY + extra <= visibleFrame.maxY
    }

    mutating func panelFrame(for compact: CGSize, extra: CGFloat = 0, up: Bool = false) -> CGRect {
        lift = up ? extra : 0
        let size = CGSize(width: compact.width, height: compact.height + extra)
        return CGRect(origin: origin(for: size), size: size)
    }

    private func clamped(_ origin: NSPoint, for size: NSSize) -> NSPoint {
        NSPoint(
            x: max(visibleFrame.minX, min(origin.x, visibleFrame.maxX - size.width)),
            y: max(visibleFrame.minY, min(origin.y, visibleFrame.maxY - size.height))
        )
    }
}

/// Only the text field needs keyboard focus. Making the glass window key changes its tint.
private final class TaskNamePanel: NSPanel {
    override var canBecomeKey: Bool { true }

    init(editor: FirstTaskEditor, parent: NSPanel) {
        let field = TimerShape.nameFieldFrame(in: parent.frame.size)
        let view = TimerHostingView(rootView: FirstTaskName(editor: editor))
        view.sizingOptions = []
        super.init(
            contentRect: parent.convertToScreen(field),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        appearance = parent.appearance
        contentView = view
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isReleasedWhenClosed = false
        isRestorable = false
        animationBehavior = .none
        isExcludedFromWindowsMenu = true
        isMovable = false
        hidesOnDeactivate = false
        level = parent.level
        collectionBehavior = parent.collectionBehavior.union(.ignoresCycle)
    }
}

final class TimerPanel: NSPanel, NSWindowDelegate {
    private let display: DisplayID
    private var placement: TimerPlacement
    private let session: TimerSession
    private let editor: FirstTaskEditor
    private var press = TimerPress()
    private var namePanel: TaskNamePanel?
    private var panelChanges: AnyCancellable?
    private var hovering: Bool?
    private var transition: Task<Void, Never>?
    private var slide: BreakSlide
    private var cupLink: CADisplayLink?
    private var cupSample = ContinuousClock.now

    override var canBecomeKey: Bool { false }

    init(session: TimerSession, clock: WallClock, display: DisplayID, visibleFrame: NSRect) {
        self.display = display
        self.session = session
        placement = TimerPlacement(visibleFrame: visibleFrame)
        let timer = TimerView(session: session, clock: clock)
        editor = timer.editor
        let view = TimerHostingView(rootView: timer)
        view.sizingOptions = []
        slide = BreakSlide(onBreak: session.timer.breakStart != nil)
        let size = slide.size
        super.init(
            contentRect: NSRect(origin: placement.origin(for: size), size: size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        appearance = NSAppearance(named: .darkAqua)
        contentView = view
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isRestorable = false
        isExcludedFromWindowsMenu = true
        isMovable = true
        acceptsMouseMovedEvents = true
        level = .floating
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications]
        delegate = self
        editor.editingChanged = { [weak self] in self?.updateKeyboardFocus() }
        view.addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited, .mouseMoved],
                owner: self, userInfo: nil))
        var title = session.selectedTask
        panelChanges = session.panelChanges.sink { [weak self] in
            guard let self else { return }
            press = TimerPress()
            if title != self.session.selectedTask {
                title = self.session.selectedTask
                resetTitle()
            }
            updateCup()
            updateTitle(at: mouseLocationOutsideOfEventStream)
        }
    }

    func windowWillClose(_ notification: Notification) {
        transition?.cancel()
        stopCup()
        panelChanges?.cancel()
        editor.perform(.cancel)
        editor.editingChanged = nil
    }

    private func updateKeyboardFocus() {
        press = TimerPress()
        if editor.isEditing {
            let field = TaskNamePanel(editor: editor, parent: self)
            namePanel = field
            addChildWindow(field, ordered: .above)
            field.makeKey()
        } else if let field = namePanel {
            namePanel = nil
            field.makeFirstResponder(nil)
            removeChildWindow(field)
            field.close()
        }
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .mouseMoved:
            updateTitle(at: event.locationInWindow)
        case .mouseEntered, .mouseExited:
            // Resizing also generates tracking events. Check where the pointer is
            // relative to the current panel, even if an old tracking area exited.
            updateTitle(at: mouseLocationOutsideOfEventStream)
        case .leftMouseDown:
            // Hold the panel still throughout a click, drag or slider adjustment.
            transition?.cancel()
            hovering = nil
        default: break
        }
        let held = press.isPressed
        switch press.handle(event, in: frame, for: session.timer, editing: editor.isEditing) {
        case .forward: super.sendEvent(event)
        case .consume: break
        case .drag(let proposed):
            press.applyDrag(proposed, to: &placement)
            position()
        case .perform(let action): session.performWidgetAction(action)
        case .edit(let action): editor.perform(action)
        }
        if held != press.isPressed { updateCup() }
        if event.type == .leftMouseUp { updateTitle(at: event.locationInWindow) }
    }

    private func updateCup() {
        cupSample = .now
        if press.isPressed || advanceCup(by: .zero) {
            stopCup()
        } else if cupLink == nil {
            let link = displayLink(target: self, selector: #selector(stepCup))
            cupLink = link
            link.add(to: .main, forMode: .common)
        }
    }

    private func stopCup() {
        cupLink?.invalidate()
        cupLink = nil
    }

    @objc private func stepCup(_ link: CADisplayLink) {
        let now = ContinuousClock.now
        let delta = cupSample.duration(to: now)
        cupSample = now
        if advanceCup(by: delta) { stopCup() }
    }

    private func advanceCup(by delta: Duration) -> Bool {
        let finished = slide.advance(
            by: delta, onBreak: session.timer.breakStart != nil,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        // The title can change height between frames. Leave its current lift intact.
        let size = CGSize(width: slide.size.width, height: frame.height)
        if frame.size != size {
            setFrame(CGRect(origin: placement.origin(for: size), size: size), display: true)
        }
        return finished
    }

    private func resetTitle() {
        transition?.cancel()
        hovering = nil
        // Reuse the right inset. A temporary clamp at the left edge isn't a drag.
        let target = placement.panelFrame(for: slide.size)
        if frame != target { setFrame(target, display: false) }
    }

    private func updateTitle(at point: NSPoint) {
        guard !press.isPressed, let name = session.selectedTask else { return }
        let inside = TimerShape.titleFrame(in: frame.size).contains(point)
        guard inside != hovering else { return }
        hovering = inside
        transition?.cancel()
        guard inside || frame.height > TimerView.size.height else { return }
        transition = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(inside ? 155 : 110))
                try await self?.resizeTitle(inside ? name : nil)
            } catch { return }
        }
    }

    private func resizeTitle(_ name: String?) async throws {
        let start = frame.height - TimerView.size.height
        let available = placement.visibleFrame.height - TimerView.size.height
        let end = name.map { TimerTitle(name: $0).growth(available: available) } ?? 0
        guard start != end else { return }
        let up = placement.growsUp(from: frame, by: end)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let began = ContinuousClock.now
        // Move the real window with the glass. Its frame remains authoritative for
        // hit testing even if a press interrupts this transition.
        while !Task.isCancelled {
            let elapsed = began.duration(to: .now) / .milliseconds(220)
            let t = reduceMotion ? 1 : min(1, elapsed)
            let height = (start + (end - start) * t * t * (3 - 2 * t)).rounded()
            let target = placement.panelFrame(for: slide.size, extra: height, up: up)
            if frame != target { setFrame(target, display: true) }
            if t == 1 { return }
            try await Task.sleep(for: .milliseconds(16))
        }
    }

    func windowDidMove(_ notification: Notification) {
        guard frame.origin != placement.origin(for: frame.size) else { return }
        // AppKit can reposition a window before the application receives a display change.
        guard DisplayID.visibleFrames()[display] == placement.visibleFrame else { return }
        placement.move(to: frame)
        position()
    }

    func updateVisibleFrame(_ visibleFrame: NSRect) {
        placement.visibleFrame = visibleFrame
        resetTitle()
        updateTitle(at: mouseLocationOutsideOfEventStream)
    }

    private func position() {
        let target = placement.origin(for: frame.size)
        if frame.origin != target { setFrameOrigin(target) }
    }
}
