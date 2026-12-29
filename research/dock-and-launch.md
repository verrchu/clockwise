# Opening Clockwise from the Dock

**27 December 2026 · [Research #134][study] for [decision #120][decision].**
This study predates the [Dock and main window change](../CHANGELOG.md#dock-and-main-window).
Clockwise now follows the recommendation below. See the
[current controls](../README.md#the-widget-menu-and-detailed-window)
and [Settings](../README.md#settings) for instructions.

## Recommendation

Keep the widget as the main way to track time. Give Clockwise a running Dock icon **and**
keep its menu bar button. The detailed window can grow beyond Calendar Demo without
changing the way people get to it.

Use this Telegram-style interaction as the design target. Launch Clockwise, choose a task,
then press **⌘W** in the detailed window. Keep working with the floating timer. Click the
Dock icon to return to the same calendar date and view. With Clockwise in front, **⌘Q**
saves and quits the app.

Make **Open main window on launch** a local preference, **on by default**. It affects
only a fresh, intentional launch. Put it in **Clockwise → Settings…** (⌘,) and make that
same settings window available from the menu bar button.

- **Always opening** is easy to discover. It also puts a large, currently empty calendar
  in front of someone who only wants the timer.
- **Always starting with just the widget** keeps the desktop clear. Someone who clicked
  the Dock icon to see the calendar would need to click it twice on a cold start.
- **Default on with an opt-out** makes the first click predictable on a new installation.
  Someone who prefers a quiet start only needs to choose it once. The cost is one setting
  and a second launch path to test.

## Precedents

- [Apple’s Mac guide][quit] explains that an app can keep running after its window closes.
  Apple’s [window guidance][windows] puts navigation and content in the primary window.
  Here, timekeeping still has a useful life outside that window.
- [Toggl Track for Mac][toggl] is a close match for all three parts. It can pin a mini-timer
  above other windows, show the timer in the menu bar and display a calendar in the main
  window. Its guide separates Dock visibility from starting at login. It doesn’t establish
  the same launch default or Dock reopen behavior.
- [Docker Desktop][docker] separates opening the dashboard on startup from starting at
  login. Its dashboard switch defaults to off. Clockwise would favor discoverability.
- [LocalSend’s Mac delegate][localsend] calls `showLocalSendFromMenuBar()` when AppKit
  asks it to reopen. That gives Dock and menu requests a common path.

## Proposed behavior and checks on a Mac

| Action | Expected result |
| --- | --- |
| Launch from Finder or a pinned Dock icon, default on | Widget, menu bar icon and one main window |
| Launch after quitting with the setting off | Widget and both icons, no main window |
| Click the running Dock icon or reopen in Finder | Show the main window with either setting |
| Choose **Show Main Window** in the task menu | Dismiss the popover and show the same window |
| Repeat while open, minimized or behind another app | Restore if needed and focus one copy |
| Close with ⌘W or the red button | Keep both icons, widget, tracking and process alive |
| Switch with ⌘Tab | Let macOS switch apps. Leave a closed window closed |
| Hide with ⌘H, then click the Dock icon | Unhide and focus the main window. Keep timing |
| Quit via ⌘Q, the Dock or the menu | Finish saving once and exit the process |

**Show Main Window** would replace **Calendar Demo** in the task menu. Put it in the
**Window** menu too, so keyboard and VoiceOver users can find it with the window closed.
Keep [standard application menus][menus], including Quit, Close Window, Minimize and Edit.
Keep task editing shortcuts working. Ordinary timer clicks should leave the current app
in front. Test name entry separately because it needs keyboard focus.

**Login and restoration.** Clockwise has no built-in login option. If added, start quietly
on a confirmed login launch. Distinguish it from a manual launch before enabling it.
Follow [Apple’s launch guidance][launch] by keeping useful context. During a run, preserve
the selected date, view and window position through close and reopen. Across launches,
remember the setting and valid window geometry, and start the calendar in the current week.
Coordinate [window restoration][restore] with this policy so it can’t open a second window
or silently override a quiet start. The last tracked task still returns paused.

## How this fits AppKit

1. **Keep the app running.** In the [earlier app][before], `Info.plist` set `LSUIElement`
   and the app delegate requested [accessory][accessory] mode. For a permanent Dock icon,
   remove both overrides and use the [regular][regular] policy. Keep the status item
   and [nonactivating panels](../Sources/Clockwise/TimerPanel.swift).
   Return false when AppKit asks [whether to quit after closing the last window][last].
   Keep the existing asynchronous save and shutdown path for Quit.
2. **Have one owner for the window.** The original `TimerMenu` cleared its calendar
   reference on close, so the next window opened in Week.
   [CalendarWindow](../Sources/Clockwise/CalendarWindow.swift) already handles
   ⌘W and sets [`isReleasedWhenClosed`][release] to false. Keep a strong reference in an
   app-level controller after close for quick reuse. Keep the timer session independent.
3. **Handle explicit requests.** Send Dock and Finder [reopen events][reopen], menu commands
   and an enabled startup request to that controller. Coalesce requests during database
   startup. Ignore them during shutdown. Unhide as needed, restore a minimized window,
   [request activation][activate] and make it key and frontmost. Preserve the existing
   [move to active Space][spaces] behavior. After handling a reopen, return false to skip
   AppKit’s default handling. General [activation][active] can happen without a request to
   open a window. Using it as the trigger could undo ⌘W on the next app switch.

### Why checking visible windows is insufficient

AppKit’s [reopen delegate][reopen] excludes panels in its default check and counts minimized
windows as visible. A settings window can also be visible while the calendar is closed.
Check the actual main window and its minimized state.

An isolated AppKit app on macOS 27.3.1 sent itself six `kAEReopenApplication` events under
the regular activation policy. Each delivered one delegate call. With no visible windows,
with just a nonactivating panel and after closing the detail window, `hasVisibleWindows`
was false. With the detail window open, minimized or restored it was true, even though
the minimized window reported `isVisible == false`.

This measured the delegate flag only. Before shipping, run the table with real Dock and
Finder actions. Try a second Space, disconnect a display, leave Settings open and edit a
task name. Test rapid clicks during startup and a relaunch after logout. Confirm that the
calendar stays reachable, the widget stays put and window actions never change the active
session or break. Check that Quit still saves the last readings.

[study]: https://github.com/verrchu/clockwise/issues/134
[before]: https://github.com/verrchu/clockwise/tree/4858da3db612c3372ee6cc870002d26b3434f5de
[decision]: https://github.com/verrchu/clockwise/issues/120
[quit]: https://support.apple.com/guide/mac-help/quit-apps-mchl834d18c2/mac
[windows]: https://developer.apple.com/design/human-interface-guidelines/windows
[toggl]: https://support.toggl.com/en-us/article/toggl-track-desktop-app-for-macos-1669b8x/
[docker]: https://docs.docker.com/desktop/settings-and-maintenance/settings/#general
[localsend]: https://github.com/localsend/localsend/blob/main/app/macos/Runner/AppDelegate.swift
[menus]: https://developer.apple.com/design/human-interface-guidelines/the-menu-bar
[launch]: https://developer.apple.com/design/human-interface-guidelines/launching
[restore]: https://developer.apple.com/documentation/appkit/nswindow/isrestorable
[accessory]: https://developer.apple.com/documentation/appkit/nsapplication/activationpolicy-swift.enum/accessory
[regular]: https://developer.apple.com/documentation/appkit/nsapplication/activationpolicy-swift.enum/regular
[last]: https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldterminateafterlastwindowclosed(_:)
[release]: https://developer.apple.com/documentation/appkit/nswindow/isreleasedwhenclosed
[reopen]: https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldhandlereopen(_:hasvisiblewindows:)
[activate]: https://developer.apple.com/documentation/appkit/nsapplication/activate()
[spaces]: https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/movetoactivespace
[active]: https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationdidbecomeactive(_:)
