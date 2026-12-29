import Foundation

enum WidgetBreaks {
    static let key = "offerBreaksOnPause"
}

extension TimerSession {
    /// Resolve Pause when the button is activated, for both pointer and accessibility actions.
    func performWidgetAction(
        _ action: TimerState.Action, at now: ContinuousClock.Instant = .now,
        defaults: UserDefaults = .standard
    ) {
        // A delayed press must not pause a choice or picker already open on another display.
        if action == .choose, timer.primaryAction == .choose,
            defaults.object(forKey: WidgetBreaks.key) as? Bool == false
        {
            perform(.pauseImmediately, at: now)
        } else {
            perform(action, at: now)
        }
    }
}
