# Clockwise for macOS

Track one task at a time without leaving the app or desktop you’re working in. **Session**
shows how long you’ve worked since the last start. **Task total** adds up the selected
task’s work across launches, including the session in progress. Each task has its own total.
Both times appear side by side in large `HH:MM:SS` digits below the task name and local time.
When you reopen the app, your last task returns paused with both readings intact.

Click **Pause** on the timer to pause work or plan a break of 5 to 60 minutes. For
one-click pauses, turn off **Offer breaks on pause** in [Settings](#settings).

![Writing in progress beside the task list with Show Main Window, Settings and Quit][tasks]

[Install the app](#installation), [see its current state](CHANGELOG.md#separate-app-storage) or
[browse the full history](CHANGELOG.md) to compare layouts, controls and behavior over time.

[tasks]: docs/changelog/issue-139-menu.png

## Installation

Use an **Apple silicon Mac (M-series) running macOS 26 or later**. We recommend
[building from source](#build-from-source) for a normal first launch. macOS may block the
[Homebrew download](#homebrew).

Both methods install the app at `~/Applications/Clockwise.app`. It includes
[GRDB](https://github.com/groue/GRDB.swift), uses the SQLite library built into macOS
and works offline.

**Switching installers?** Quit the app first. Move your own manual copy to a safe folder
before switching to Homebrew. Uninstall the cask before switching to a source build.
Leave unrelated apps in place. [Saved tasks](#saved-tasks) live outside the app bundle.

### Build from source

Install Xcode or Command Line Tools with Swift 6.2+ and the macOS 26+ SDK. Download and
extract **Source code (zip)** from the [latest release][release] or clone this repository.
Run the installer from the source directory.

```sh
./install.sh
```

The first build needs internet access to fetch Swift packages. The installer creates your
Applications folder if needed, requires no administrator access and never opens or quits
the app. To update, quit the app, get the new source and run `./install.sh` again.
If the build reports a conflict in `dist`, move your own previous build aside and retry.

### Homebrew

**First launch may be blocked.** Homebrew installed v0.1.0 in our test, but macOS rejected
the app during a [Gatekeeper][gatekeeper] check (`spctl`). The download has an ad hoc
signature and Apple hasn’t notarized it.

With [Homebrew](https://brew.sh) installed, get the [prebuilt release][release] from the
maintainer’s [personal tap][tap].

```sh
brew install --cask --appdir="$HOME/Applications" verrchu/tap/clockwise
```

If macOS blocks launch, keep your security settings in place. Run
`brew uninstall --cask verrchu/tap/clockwise` and [build from source](#build-from-source).

To update, quit the app and run both commands.

```sh
brew update
brew upgrade --cask --appdir="$HOME/Applications" verrchu/tap/clockwise
```

[release]: https://github.com/verrchu/clockwise/releases/latest
[tap]: https://github.com/verrchu/homebrew-tap
[gatekeeper]: https://support.apple.com/en-us/102445

### Run the timer

After installing with [Homebrew](#homebrew) or [from source](#build-from-source),
choose **Go → Home** in Finder and open **Applications**. Look for **Clockwise**, with a
mint beam crossing two rings on a dark blue square. Double-click it to open the timer.

**Moving from an earlier app identity?** Even the [first build with this name][first-name]
used a different bundle identifier. This version starts with an empty task list, default
settings and a new window position. It leaves earlier data alone. It does not import it.
Keep your old copy if you need to open its history.

[first-name]: CHANGELOG.md#clockwise

## Product commitments

- **Free and open source.** The official app will always be free and open source.
  There are no paid plans, subscriptions or in-app purchases.
- **Local only.** The app has no accounts or sign-in. All your data stays on your Mac.
  There’s no cloud sync or telemetry. It [saves your tasks](#saved-tasks), work
  sessions and breaks locally.
- **Mac desktop only.** We support only macOS on Macs with Apple M-series chips. We don’t
  maintain compatibility with Intel Macs, other platforms or older macOS releases.

## The widget, menu and detailed window

The app stays in the Dock and the menu bar while it runs.

- **Floating widget** — The Liquid Glass timer starts near the top right of each
  display and follows you across Spaces. Use it to start a session, pause or take a break.
- **Menu bar icon** — Click the single-color rings and beam to
  [create or switch tasks](#start-or-switch-tasks), check totals, show the main window,
  open Settings or quit.
- **Main window** — The [calendar](#calendar) opens at launch by default. Close it
  with **⌘W** or the red close button and keep tracking with the widget.

Click the running app’s Dock icon, reopen it in Finder or choose **Show Main Window** in
the task list or **Window** menu. Each brings back the same window, even if you minimized
it or hid the app. Switching apps with **⌘Tab** leaves a closed window closed.

## Settings

Choose **Settings…** in the task list or **Clockwise → Settings…** in the application menu.
With the app in front, you can also press **Command-comma**. Both switches start on.
The app remembers each choice on this Mac.

- **Open main window on launch** — Turn this off to start with just the timer and both
  icons. The change takes effect on the next launch. You can always open the calendar
  from the Dock. This setting doesn’t start the app at login.
- **Offer breaks on pause** — Turn this off to [pause in one click](#start-take-a-break-or-pause)
  on the widget. The task list always pauses work immediately.

![Settings with independent switches for opening the main window and offering breaks][settings]

[settings]: docs/changelog/issue-139-settings.png

## Start or switch tasks

The first launch starts with an empty list. Until you start a task, Session and Task total show
`--:--:--` and the round **Play** button is disabled.

- **Start from the timer.** Click **Create Task** beside the clock and type a name. Press
  Return or click the mint triangle to create and start the task on every display.
- **Plan tasks in the menu.** Click the rings in the menu bar. Choose **Create Task** for
  the first task or **New Task…** for another. Type a name and click **Create** or press
  Return. The task appears at `00:00:00`. It stays idle until you click its **Play** button.
  Adding a task leaves your selection alone. Work and breaks keep counting.
- **Start or switch from the list.** Click **Play** beside a task. Switching tasks pauses
  the old one and ends any timed break. Each session starts at zero and the task keeps its
  own total. The running task’s **Pause** bars and total turn mint. Hover over a shortened
  name to see it in full.
- **Pause from the list.** Click the running row’s **Pause** button to freeze both readings
  immediately on every display. This works the same with either break setting.

Only **Play** and **Pause** respond to clicks in each task row. The menu stays open as
you add tasks, switch or pause. Click outside it or press Escape to close it. While entering
a name, **×** or Escape cancels the draft. Starting your first task clears any competing
drafts on the timers.

Use a unique, nonblank name on one line. The app trims spaces at the ends and ignores
case when checking for duplicates. If the task is already in the list, use **Play** beside
its name to start it. You can type **Untitled** like any other name.

For example, write for 10 minutes, read for 5 and write for 3 more. The timer shows
**Writing**, Session `00:03:00` and Task total `00:13:00`. Reading stays at `00:05:00`
in the menu. See the [original task switching mockups](research/task-switching.md).

## Read a long task name

The timer shows short names on one line beside the clock. Longer names use up to two
smaller lines, ending in an ellipsis if there’s more to read.

**Hover over the name** to expand the header on that display. The clock stays centered
beside the larger text. Up to four lines fit at once. For longer names, scroll over the text
to read the rest. Move the pointer off the name to shrink the header.

The header grows upward when there’s room and downward near the top of the screen.
You can still drag the name to move the timer, even during a break.

![The two-line task name expands to show “engineering team in Berlin” beside the clock][names]

[names]: docs/changelog/issue-121-task-names.png

## Calendar

The calendar starts in **Week** on the current local date. The date, view switcher and
navigation buttons share one row above the dark gray glass grid. Weekends look the same
as weekdays. A white ring marks today in Week, Month and Year.

Close and reopen the main window during the same run to return to the same date and view.
After quitting, the app remembers the window’s size and position where they fit on the
available display. You can resize it down to 970 × 632 points on a display with that much room.

- Switch between **Day**, **Week**, **Month** and **Year** with the buttons at the top or
  **⌘1** through **⌘4**. Each view keeps the same date in sight.
- Use the chevrons or the left and right arrow keys to move by one day, week, month or year.
  Choose **Today** or press **⌘T** to return to the current local date.
- In **Day** and **Week**, scroll the hours directly below the dates. Spread two fingers
  on the trackpad to zoom in to a single hour. Pinch to see up to a full day. The time
  under the pointer stays in place until the timeline reaches midnight.
- Use **⌘+** and **⌘−** to zoom around the middle of the grid. **⌘0** restores the original
  spacing. Switching directly between Day and Week keeps your zoom and position. At high
  zoom, short ticks show individual minutes. A white line and time label mark the current
  minute when it is in view.
- Scroll up or down in **Month** with a trackpad or mouse wheel. Six weeks slide under
  fixed weekday labels. You can stop with December and January on screen together.
  The heading shows the month in the middle of the grid.
- Scroll up or down in **Year** to move to the previous or next full year. The arrow
  keys and chevrons update all twelve months in place, even after scrolling.
- Click a date in Week, Month or Year to open Day. Click a month name in Year to open Month.

**Day** and **Week** show each stretch of work on the local time grid. A mint waveform marks
the running session as it grows to the white line. A new session gets a small label next to
the line until there’s room inside the block. Pauses and breaks leave gaps.

Click any block to see the full task name, start, end and elapsed time. If several short
sessions are too close to pick separately, one click lists them in order. The calendar is
read-only. Use the widget or task list to start, switch or pause work.

Overlapping times share equal-width lanes. A session that crosses midnight appears on both
days. When clocks spring forward, the skipped hour stays empty. When clocks fall back,
sessions in the repeated hour can appear side by side. Click either part to see the full
session and its measured duration.

![Week with overlapping sessions on Thursday and a live mint block on Sunday][calendar]

**[Month][month-work]** combines each task’s sessions into one row per day. The running task
comes first with a mint outline and a **Live** label. Other tasks follow, longest first.
Hover over a date to see all names and durations, including any hidden behind a count like
`+4`. A row shows `<1m` for less than a minute, `42m` for 42 minutes or `1:42` for an hour
and 42 minutes.

**[Year][year-work]** shades dates blue as work adds up, reaching the strongest shade at six
hours. A mint circle marks work in progress. Hover over a date to see the day’s work in
whole minutes. A session of 90 seconds shows one minute, but all 90 seconds contribute to
the shade. Overlapping time counts once.

Both views split sessions at local midnight and update live totals every minute. The app
reads work from this Mac and never requests access to Apple Calendar. If work history can’t
load, choose **Retry** below the header.

[calendar]: docs/changelog/issue-150-timeline-week.png
[month-work]: docs/changelog/issue-151-overview-month.png
[year-work]: docs/changelog/issue-151-overview-year.png

## Saved tasks

The app saves tasks, work and breaks in the background. It saves each new task, each second
of active time and each start, switch or stop. The timer and task list respond as you click.
If a save takes several seconds, the timer keeps counting. The next save for that session can
cover several ticks at once. If many changes are waiting, the app disables task controls
until there’s room for more. You can still quit.

**Quit** ends the current session or break at the moment you choose it. The timer shows
the final, rounded work readings while the app saves pending changes and closes. If it
closes unexpectedly, it recovers up to the last successful save. Time while the app was
closed adds nothing to your readings.

On reopening, the last task you tracked is paused. **Session** shows its last stretch of
work, even if you quit during a break. **Play** starts at zero and keeps **Task total**.
If you’ve created tasks but never started one, the list returns with no task selected.

See [Writing paused after reopening][restored] in the first version with saved tasks.

The app keeps its SQLite database at
`~/Library/Application Support/com.github.verrchu.clockwise/tracking.sqlite`.
The installed app and development builds use the same file. Only one copy can use it at a time.

- If the app can’t open the file, it explains why and quits without replacing it. Close any
  other copy, check permissions or update the app as directed. For a damaged file, preserve
  the original before restoring a backup.
- If the app reports multiple hard links, quit all copies of the app before using an
  independent copy of the database. Two paths to the same file can interfere with recovery.
- If a save fails, check free space and write access, then choose **Retry**. The app retries
  the change at its original time before saving later actions. **Quit Without Saving** discards
  changes since the last successful save.

[restored]: docs/changelog/issue-74-restored.png

## Local time

The clock beside the task name always shows 24-hour local time in `HH:mm` on every
display. It updates each minute, even before you start work, while you choose a break
duration, and during a pause or break. It also updates when your Mac wakes
or the system time or time zone changes.

## Appearance

The timer, task menu and calendar use dark glass and white text in both Light Mode and
Dark Mode. The glass picks up colors from the window underneath. The calendar uses a
graphite tint to keep the grid legible across a large area. In the menu, a subtle dark tint
helps keep labels readable over white documents. The running row has a darker green
background behind its mint total. A thin highlight follows the top and bottom edges of
the timer. macOS chooses the color of the rings and beam to keep them visible on light
and dark menu bars.

Play, Pause, Back and the small cup beside the slider sit on translucent circles. Break and
Pause use the same subtle edge highlights on wider buttons. Hovering brightens only enabled
buttons. With **Reduce Motion** enabled, highlights change immediately and the header
resizes without animation. The break cup appears and disappears without sliding, and the
steam stays still.

If the timer is hard to read over a bright document, drag it to a darker area. You can
also enable **Increase Contrast** in macOS to darken the timer, task menu and calendar.
**Reduce Transparency** makes their backgrounds opaque.

## Start, take a break or pause

When you [start a task](#start-or-switch-tasks), the round button shows mint pause bars.
Choose [Settings](#settings) to change **Offer breaks on pause**.
The app remembers this choice on your Mac across launches and uses it on every display.

- **Off** — Click **Pause** on the timer to freeze both readings immediately. No break
  starts. Click **Play** to begin a new session and continue the task total.
- **On (default)** — Click **Pause** on the timer to replace the readings with three controls.

The switch takes effect the next time you click the round **Pause** button. If the choices
or duration slider are open, you can still finish or go back. A break already in progress
keeps its elapsed time and allotted duration.

**Work keeps counting while you decide.** You can open the choice on one display and
finish on another.

| Control | Position | What happens |
| --- | --- | --- |
| Back | Mint arrow at the far left | Return to the same running session |
| Break | White cup in place of Session | Choose how long to spend away |
| Pause | White bars in place of Task total | Freeze both readings without a break timer |

Click **Break** to see a slider and the selected minutes. Each time you open it, the
slider starts at **5 minutes**. Click or drag along the scale to choose 5 to 60 minutes
in five-minute steps. The first interval from 0 to 5 is dimmed. Dragging toward zero
stops at 5. All displays show the same selection.

![Back and a white cup beside a 0–60 slider with 20 minutes selected][picker]

Click the **white cup beside Back** to freeze both work readings and start the break.
**Back** from either screen returns directly to your running session. Pausing or switching
tasks from the list discards an unconfirmed selection.

The readings switch immediately as the glass and large white cup slide out together
to the left over 240 milliseconds. **Elapsed** counts up from `00:00:00` and **Allotted**
shows the duration you chose. Both use `HH:MM:SS`, so 60 minutes appears as `01:00:00`.
Blue fills the inner capsule from left to right, flowing around the **Play** button.

![Five seconds into an hour-long break with a large white cup on the left][break-cup]

When the blue fill reaches the right edge, it stays full and Elapsed keeps counting.
There’s no alert or automatic restart. After a pause or at any point in a break, click
**Play** to start a **new session** at zero. Task total continues from its frozen value.
Time away never counts toward work.

When you resume or switch tasks, the cup slides back behind the timer. Click **Play**
while the cup is sliding out and it reverses from that point.

[picker]: docs/changelog/issue-75-break-picker.png
[break-cup]: docs/changelog/issue-100-break.png

Session and Task total tick together. The timer rounds each completed session to the nearest
second, with half a second rounding up. This applies when switching tasks, too. Choose Pause
after 10.75 seconds and Session shows 11 seconds. Task total gains those same 11 seconds.
Both readings wait one full second after a new start before their next tick. If your Mac
sleeps, the active work or break timer includes that time. Paused readings stay fixed.

## Displays and controls

- Press and release inside the same button. Clicking a task name in the list or on the timer,
  a reading, a heading or the divider leaves tracking alone.
- When you click **Create Task** on the timer, the name field takes keyboard focus.
  The timer stays in place and keeps the same glass tint while you type. Starting the task
  or cancelling the draft releases focus.
- The timer floats above ordinary windows and follows the active Space as you switch desktops.
  Full-screen apps and higher-level windows may affect visibility.
- Drag the header or readings to move the timer on that display. Dragging from a button
  moves the timer without pressing the button. Dragging the slider adjusts the duration
  in place. Dragging inside the name field selects text. At a screen edge, the timer
  moves back as soon as you reverse direction.
- Each copy keeps its position across apps and Spaces. The break cup adds 92 points on
  the left. Near the left edge, the timer shifts right just enough to fit. It returns
  when the break ends unless you moved it. Dragging the large cup moves that copy.
  Clicking the large cup leaves the break running. A press or drag holds the slide in
  place until you release.
- Connect another display in extended mode to see the same task and readings there.
  Disconnecting it removes only that copy. New timers start at the top right.
- With VoiceOver, each task in the menu has a **Play** or **Pause** button that includes the
  task name. On the timer, choose **Create task** to reach **Task name**, **Start task** and
  **Cancel new task**. Once a task starts, the round button reports its state, full name and
  work times. During a break it also reports **Elapsed** and **Allotted**. While choosing,
  separate Back, Break and Pause buttons share a group with the work readings. Choose
  **Break** to adjust the **Break duration** slider. The small cup announces the selected
  duration, such as **Start a 20-minute break**. The clock has a separate **Local time** label.
- To quit, press **⌘Q** with the app in front or choose **Quit** from the Dock icon or
  task list. You can also Control-click or right-click the timer and choose **Quit Clockwise**.

Quitting closes all windows and timers and ends the active work session or break.

## Example workflow

Leave **Offer breaks on pause** enabled and start **Writing** at 09:00. After 9 minutes
55 seconds, click **Pause**, choose **Break** and set 20 minutes. Click the cup at 09:10.
All ten minutes count toward Writing.

| Moment | Clock | Left reading | Right reading | Blue fill |
| --- | --- | --- | --- | --- |
| Start Writing | `09:00` | Session `00:00:00` | Task total `00:00:00` | — |
| Click the cup | `09:10` | Elapsed `00:00:00` | Allotted `00:20:00` | 0% |
| Five minutes in | `09:15` | Elapsed `00:05:00` | Allotted `00:20:00` | 25% |
| Halfway | `09:20` | Elapsed `00:10:00` | Allotted `00:20:00` | 50% |
| One minute over | `09:31` | Elapsed `00:21:00` | Allotted `00:20:00` | 100% |
| Click Play | `09:31` | Session `00:00:00` | Task total `00:10:00` | — |
| Write for two minutes | `09:33` | Session `00:02:00` | Task total `00:12:00` | — |

## Open questions

- **Drawing the overlay** — Should I also be able to resize the timer or draw freely on the screen?
- **Full-screen apps** — How should the overlay behave when an app enters or leaves full screen?

## Development

Run `./build.sh` to build `dist/Clockwise.app` with Swift Package Manager and an ad hoc signature
for this Mac. Double-click it in Finder or use `./run.sh` to build and open it. Running `./run.sh`
again leaves an open timer intact. Quit first to try a changed build. Neither development script
updates your installed copy.

To prepare a versioned Apple silicon ZIP locally, follow the [packaging guide](docs/packaging.md).
The packaging script leaves your installed copy and GitHub releases alone.

To change the product name, follow the [rename checklist](docs/renaming.md).
Run `./Tests/rename.sh` to check the rename script in a temporary project.

[Format changed Swift files](GUIDELINES.md#swift-formatting) before staging them. The guide
also explains how to enable the optional pre-commit check for this clone.

See the [database diagram and migration guide](docs/database.md). [Package.resolved](Package.resolved)
pins GRDB and the test dependencies. Swift Package Manager embeds the SQL scripts, and GRDB
records the completed migrations in the database. Storage tests use temporary directories.
For manual checks with sample data, isolate the test app’s home directory from your own.

Run `./Tests/install.sh` to check the Dock policy, icon, installation and updates in a temporary
home without launching the app. Running `swift test` requires full Xcode because the
test-only [SnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing) library
imports XCTest. The standalone Command Line Tools still suffice to build and install the app.
See [visual regression tests](GUIDELINES.md#visual-regression-tests) for toolchain selection,
image comparisons and updating references.

[Hosted PR checks are paused](GUIDELINES.md#manual-pr-checks) because GitHub’s macOS runners
can take a long time to become available. Keep the [workflow](.github/workflows/pr-checks.yml)
up to date and leave it idle. Every PR still gets independent review.

For app, build or test changes, run the formatter check and full Swift suite locally.
Use a clean checkout with Xcode 27.3 selected.

```sh
./.githooks/pre-commit --all
swift test --force-resolved-versions
```

The formatting check reads the Git index, including `Package.swift`, without rewriting files.
Include the results for the reviewed commit on the PR. For documentation-only changes,
check the affected content and links.

Run `swift test` to check task creation from the timer and menu, idle rows, direct pauses,
competing drafts, name validation, switching, per-task totals,
fresh sessions, rounding, synchronized ticks, changing the break setting during a choice or
break, the slider and confirmation, elapsed and allotted break time, the cup slide and its
reversal, clicks, drags, placement, local time changes, calendar navigation, hover highlights
and accessibility settings. Tests check compact and expanded task names, the menu bar icon
and the blue fill at 1× and 2×. [Window tests](Tests/ClockwiseTests/AppWindowTests.swift)
cover the launch preference, early reopen requests, window bounds and menu commands.
[Calendar tests](Tests/ClockwiseTests/CalendarTests.swift) cover continuous weeks, year
paging, leap days and repeated changes of scroll direction.
[Year grid tests](Tests/ClockwiseTests/CalendarYearDaysTests.swift) check date placement,
clicks, tooltips and accessibility after resizing or changing years.
[Calendar appearance tests](Tests/ClockwiseTests/CalendarAppearanceTests.swift) check the
compact header, timeline spacing, weekday and weekend digits, today’s ring and glass tint.
[History reader tests](Tests/ClockwiseTests/WorkHistoryTests.swift) cover overlapping work,
breaks, exact switches and recovery.
[Calendar history tests](Tests/ClockwiseTests/CalendarHistoryTests.swift) check local days,
bounded queries, visibility, live readings and failed reads.
[Timeline tests](Tests/ClockwiseTests/TimelineBlockTests.swift) check overlapping lanes,
short sessions at different zoom levels, midnight, clock changes and the live marker.
[Month and Year tests](Tests/ClockwiseTests/CalendarActivityTests.swift) check task totals,
the running task’s position, overlapping work, local midnight and days with 23 or 25 hours.

Tests also cover database upgrades, one-second saves, shutdown and recovery. The
[background save tests](Tests/ClockwiseTests/AsyncStorageTests.swift) hold a real write open
while the timer advances, switches tasks and quits. They also check slow startup, retries,
discarding unsaved changes and rollback on cancellation.

We chose Swift for time tracking, SwiftUI for native Liquid Glass controls and AppKit for the
floating panels across Spaces. See [the technology decision](research/macos-stack.md) for
alternatives, macOS support and parallel development. The
[Control Center comparison](research/control-center-glass.md) covers the original capsule.
The [volume bubble study](research/volume-bubble.md) compares the two-reading timer with
macOS and BetterDisplay and explains the choice of dark glass.

The [Mac timer comparison](research/macos-timer-comparison.md) explores task switching,
floating controls and breaks in the seven apps on the
[original shortlist](research/macos-timer-shortlist.md).

The [Dock and launch study](research/dock-and-launch.md) explains how the main window
works alongside the timer. The [Apple Calendar study](research/apple-calendar.md) compares
ways to export a session and explains why the app keeps its history in SQLite.

The project owner directs the product. AI agents turn specifications, feature requests and bug
reports into GitHub issues, reviewed pull requests and merged changes. See the
[development guidelines](GUIDELINES.md) for the workflow and
[Computer Use approvals](research/computer-use-approvals.md) for desktop testing.

See the [publishing comparison](research/publishing.md) for distribution options and costs.
Maintainers can [preview a release package and upload a GitHub draft](docs/upload.md).
The preview works offline. Publication requires a separate decision.

## License

The [Zero-Clause BSD license (0BSD)](LICENSE) covers the app’s own code. You may use,
copy, modify and distribute it for any purpose, including commercial use, without giving
credit, publishing your changes or using the same license for your own work.

GRDB has its own [MIT license](Resources/GRDB-LICENSE.txt). The app bundle includes this
notice in `Contents/Resources/GRDB-LICENSE.txt`. Keep it with redistributed copies.

This project was generated using AI under human direction. It is provided as is, without any
warranty or commitment to maintenance, support or continued development.
