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
        case 20...: 60
        // At full-day zoom on a short display, label every second or third hour.
        default: 60 * Int(ceil(20 / max(1, hourHeight)))
        }
    }

    // A row boundary can coincide with a viewport edge. Move only the label,
    // leaving the grid, pointer anchor and current-time line at their exact positions.
    static func labelOffset(
        at minuteOfDay: Int, hourHeight: CGFloat, marker: CGFloat?, pinned: ClosedRange<CGFloat>?
    ) -> CGFloat? {
        let step = labelStep(hourHeight: hourHeight)
        guard minuteOfDay.isMultiple(of: step) else { return nil }
        let y = CGFloat(minuteOfDay) * hourHeight / 60
        let spacing = CGFloat(step) * hourHeight / 60
        let top = pinned?.lowerBound ?? 0
        if let pinned, abs(y - pinned.upperBound) < 8 { return nil }
        if y < top - 0.5 && y > top - 8 { return nil }
        let offset = abs(y - top) < 8 ? top + 8 - y : 0
        guard spacing - offset >= 20 else { return nil }
        if let marker, abs(y + offset - marker) <= 18 { return nil }
        return offset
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
    @ViewBuilder var content: (ClosedRange<CGFloat>?) -> Content

    func makeNSView(context: Context) -> TimelineScroller {
        let scroll = TimelineScroller()
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.horizontalScrollElasticity = .none
        scroll.verticalScrollElasticity = .automatic
        scroll.verticalLineScroll = 36
        let host = NSHostingView(rootView: content(nil))
        host.sizingOptions = []
        scroll.documentView = host
        return scroll
    }

    func updateNSView(_ scroll: TimelineScroller, context: Context) {
        guard let host = scroll.documentView as? NSHostingView<Content> else { return }
        scroll.onPin = { [weak host] edge in host?.rootView = content(edge) }
        host.rootView = content(scroll.pinned)
        scroll.centerOnToday(now, request: returnToNow)
    }
}

final class TimelineScroller: NSScrollView {
    private var scale = TimelineScale()
    private var previousSize = NSSize.zero
    private var lastRequest: Int?
    private var pendingHour: CGFloat?

    var onPin: ((ClosedRange<CGFloat>?) -> Void)?
    private(set) var pinned: ClosedRange<CGFloat>?

    override func reflectScrolledClipView(_ clip: NSClipView) {
        super.reflectScrolledClipView(clip)
        guard let documentView, clip.bounds.height > 0 else { return }
        let height = clip.bounds.height
        let last = max(0, documentView.frame.height - height)
        let top = min(last, max(0, clip.bounds.minY))
        let edge = top == 0 || top == last ? top...(top + height) : nil
        guard pinned != edge else { return }
        pinned = edge
        // AppKit also calls this during layout. Defer and ignore stale edge changes.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.pinned == edge else { return }
            self.onPin?(edge)
        }
    }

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
