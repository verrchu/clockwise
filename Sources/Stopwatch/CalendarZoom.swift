import SwiftUI

/// The timeline covers a local clock face, including on days with a time change.
/// Keep the default hour spacing until the user chooses a visible range.
struct TimelineScale {
    private var visibleHours: CGFloat?

    enum Change {
        case magnify(CGFloat)
        case reset
    }

    func hourHeight(in height: CGFloat) -> CGFloat {
        if let visibleHours { return height / visibleHours }
        return min(height, max(52, height / 24))
    }

    mutating func change(_ change: Change, height: CGFloat) {
        guard height > 0 else { return }
        switch change {
        case .magnify(let delta):
            guard delta != 0 else { return }
            // AppKit sends a succession of small increments. Opposite increments
            // should return to the same scale regardless of the event rate.
            let hours = height / hourHeight(in: height) * exp(-delta * 1.65)
            visibleHours = min(24, max(1, hours))
        case .reset:
            visibleHours = nil
        }
    }

    static func labelStep(hourHeight: CGFloat) -> Int {
        switch hourHeight {
        case 252...: 5
        case 120...: 15
        case 76...: 30
        default: 60
        }
    }

    func origin(for hour: CGFloat, at anchor: CGFloat, height: CGFloat) -> CGFloat {
        let scale = hourHeight(in: height)
        return max(0, min(24 * scale - height, hour * scale - anchor))
    }
}

/// Let AppKit scroll the document, including wheel input and trackpad momentum.
/// Reflow the rows instead of magnifying the type and the day columns.
struct TimelineScroll<Content: View>: NSViewRepresentable {
    let now: CGFloat
    let returnToNow: Int
    @ViewBuilder var content: () -> Content

    func makeNSView(context: Context) -> TimelineScroller {
        let scroll = TimelineScroller()
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.horizontalScrollElasticity = .none
        scroll.verticalScrollElasticity = .automatic
        scroll.verticalLineScroll = 36
        let host = NSHostingView(rootView: content())
        host.sizingOptions = []
        scroll.documentView = host
        return scroll
    }

    func updateNSView(_ scroll: TimelineScroller, context: Context) {
        (scroll.documentView as? NSHostingView<Content>)?.rootView = content()
        scroll.centerOnToday(now, request: returnToNow)
    }
}

final class TimelineScroller: NSScrollView {
    private var scale = TimelineScale()
    private var previousSize = NSSize.zero
    private var lastRequest: Int?
    private var pendingHour: CGFloat?

    func centerOnToday(_ hour: CGFloat, request: Int) {
        guard request != lastRequest else { return }
        lastRequest = request
        pendingHour = hour
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let size = contentSize
        guard size.height > 0, size.width > 0, previousSize != size || pendingHour != nil else {
            return
        }
        let previous = max(1, previousSize.height)
        let center =
            pendingHour ?? (contentView.bounds.minY + previous / 2) / scale.hourHeight(in: previous)
        previousSize = size
        pendingHour = nil
        position(hour: center, at: size.height / 2)
    }

    override func magnify(with event: NSEvent) {
        let local = contentView.convert(event.locationInWindow, from: nil)
        zoom(.magnify(event.magnification), at: local.y - contentView.bounds.minY)
    }

    // Only the Day and Week timeline handles these shortcuts.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let key = event.charactersIgnoringModifiers
        let change: TimelineScale.Change
        switch (flags, key) {
        case (.command, "+"), (.command, "="), ([.command, .shift], "+"),
            ([.command, .shift], "="):
            change = .magnify(0.18)
        case (.command, "-"):
            change = .magnify(-0.18)
        case (.command, "0"):
            change = .reset
        default:
            return super.performKeyEquivalent(with: event)
        }
        zoom(change, at: contentSize.height / 2)
        return true
    }

    func zoom(_ change: TimelineScale.Change, at y: CGFloat) {
        let height = contentSize.height
        guard height > 0 else { return }
        let anchor = min(height, max(0, y))
        let hour = (contentView.bounds.minY + anchor) / scale.hourHeight(in: height)
        scale.change(change, height: height)
        position(hour: hour, at: anchor)
    }

    private func position(hour: CGFloat, at anchor: CGFloat) {
        let size = contentSize
        let height = scale.hourHeight(in: size.height)
        documentView?.setFrameSize(NSSize(width: size.width, height: height * 24))
        let y = scale.origin(for: hour, at: anchor, height: size.height)
        contentView.scroll(to: NSPoint(x: 0, y: y))
        reflectScrolledClipView(contentView)
    }
}
