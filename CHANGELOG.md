# Clockwise history

| From | Change | To |
| --- | --- | --- |
| [Requirements][plan] | [Build the first timer (#6)][p6] | [Floating capsule][fixed] |
| [Floating capsule][fixed] | [Remove the window shadow (#14)][p14] | [No window shadow][flat] |
| [No window shadow][flat] | [Allow dragging (#17)][p17] | [Movable capsule][move] |
| [Movable capsule][move] | [Enlarge the digits (#18)][p18] | [Stacked timer][stack] |
| [Stacked timer][stack] | [Add displays (#21)][i21] | [Shared timer][shared] |
| [Shared timer][shared] | [Add a Quit menu (#23)][i23] | [Menu bar icon][bar] |
| [Menu bar icon][bar] | [Click anywhere (#22)][i22] | [Compact timer][compact] |
| [Compact timer][compact] | [Add sessions (#29)][i29] | [Session and total][dual] |
| [Session and total][dual] | [Rename the app (#33)][i33] | [Stopwatch][watch] |
| [Stopwatch][watch] | [Align the ticks (#38)][i38] | [Synchronized readings][sync] |
| [Synchronized readings][sync] | [Time breaks (#36)][i36] | [Break timer][breaks] |
| [Break timer][breaks] | [Keep the overlay dark (#41)][i41] | [Dark glass][dark] |
| [Dark glass][dark] | [Choose how to stop (#44)][i44] | [Break or Pause][choice] |
| [Break or Pause][choice] | [Add a local clock (#50)][i50] | [Local time][clock] |
| [Local time][clock] | [Add install.sh (#54)][i54] | [Local installation][install] |
| [Local installation][install] | [Add the app icon (#56)][i56] | [App icon][icon] |
| [App icon][icon] | [Switch tasks (#71)][i71] | [Task switching][tasks] |
| [Task switching][tasks] | [Darken menu (#78)][i78] | [Task menu contrast][menu] |
| [Task menu contrast][menu] | [Fix dragging (#79)][i79] | [Screen edges][edges] |
| [Screen edges][edges] | [Remove Show Clock (#84)][i84] | [Permanent clock][always] |
| [Permanent clock][always] | [Match the app icon (#72)][i72] | [Menu bar rings][rings] |
| [Menu bar rings][rings] | [Create a task (#81)][i81] | [Empty menu][empty] |
| [Empty menu][empty] | [Name the first task (#73)][i73] | [First task][first] |
| [First task][first] | [Keep the timer visible (#92)][i92] | [Steady timer][steady] |
| [Steady timer][steady] | [Task list controls (#90)][i90] | [Task list][list] |
| [Task list][list] | [Keep the glass tint (#96)][i96] | [Steady glass][tint] |
| [Steady glass][tint] | [Plan a break (#75)][i75] | [Break duration][picker] |
| [Break duration][picker] | [Show break progress (#98)][i98] | [Break progress][progress] |
| [Break progress][progress] | [Lighten the menu (#82)][i82] | [Menu glass][glass82] |
| [Menu glass][glass82] | [Signal a break (#100)][i100] | [Steaming cup][cup100] |
| [Steaming cup][cup100] | [Save tasks locally (#74)][i74] | [Saved tasks][saved74] |
| [Saved tasks][saved74] | [Adopt GRDB (#107)][i107] | [GRDB storage][grdb107] |
| [GRDB storage][grdb107] | [Save in the background (#108)][i108] | [Background saves][async108] |
| [Background saves][async108] | [Browse dates (#122)][i122] | [Calendar Demo][calendar122] |
| [Calendar Demo][calendar122] | [Expand task names (#121)][i121] | [Long task names][names121] |
| [Long task names][names121] | [Slide the cup (#127)][i127] | [Sliding break cup][slide127] |
| [Sliding break cup][slide127] | [One-click pause (#138)][i138] | [Optional breaks][optional138] |
| [Optional breaks][optional138] | [Dock icon (#139)][i139] | [Main window][dock139] |
| [Main window][dock139] | [Scroll (#141)][i141] | [Scrolling calendar][scroll141] |
| [Scrolling calendar][scroll141] | [Restyle (#126)][i126] | [Graphite calendar][glass126] |
| [Graphite calendar][glass126] | [Zoom (#142)][i142] | [Timeline zoom][zoom142] |
| [Timeline zoom][zoom142] | [Show work (#150)][i150] | [Work sessions][timeline150] |
| [Work sessions][timeline150] | [Daily totals (#151)][i151] | [Month and Year][work151] |
| [Month and Year][work151] | [Faster paging (#170)][i170] | [Year paging][year170] |
| [Year paging][year170] | [Rename (#181)][i181] | [Clockwise][clockwise181] |
| [Clockwise][clockwise181] | [Fresh start (#189)][i189] | **[Separate storage][fresh189] (current)** |

## 29 December 2026

### Separate app storage

The [first Clockwise build][clockwise181] kept the previous app’s identity.
[Issue #189][i189] gives the app its own identifier and [data folder][data189].
The first launch starts with an empty task list, default settings and a new window
position. Earlier databases and preferences stay untouched. Keep the older app if you
need its history. [Source at `d3dc6d5`][s189]

- **Timer** — A movable glass timer follows you across Spaces on every display. It shows
  local time, the task name, session and task total. Create a task on the timer to start
  tracking or choose one from the menu bar. A timed break shows a cup and a blue fill.
- **Calendar** — Day and Week show work periods. Month groups them by task and Year
  shades dates by time worked. Close the calendar to keep tracking and reopen it from
  the Dock. Settings can hide the calendar at launch or skip break choices on pause.
- **Storage** — Clockwise saves locally on changes and every active second. Quitting
  ends work or a break. On later launches, the last tracked task returns paused.

### Clockwise

[Issue #181][i181] renames Stopwatch to **Clockwise** in Finder, the Dock, menus,
VoiceOver and the calendar title. The [rings and beam icon][c56] and [Year paging][year170]
layout stay the same. [Updating from Stopwatch][update181] keeps your tasks, history,
settings and window placement. [Source at `356299c`][s181]

- **Timer** — A movable glass timer follows you across Spaces on every display. It shows
  local time, the task name, session and task total. Start a task here or switch tasks in
  the menu bar. Pause directly or plan a break of 5 to 60 minutes. A cup and blue fill
  show break progress. **Play** starts a fresh session.
- **Calendar** — Day and Week show work periods on a timeline, Month groups work by task
  and Year shades dates by time worked. Close the window with **⌘W** and keep tracking.
  Reopen it from the Dock or the menu bar.
- **Storage** — Clockwise saves locally on changes and every active second. Quit to end a
  session or break. The last task reopens paused with both readings intact.

### Paging through years

[Month and Year][work151] added work shading to the annual calendar. Moving through
several years could make the window hesitate. [Issue #170][i170] keeps the page in
place for the arrow keys and chevrons and draws each month’s dates together. This cuts
the delay when paging by keyboard, mouse or trackpad. [Source at `78d59dc`][s170]

Press **⌘4** for the [twelve-month grid][c151year]. Scroll up or down one year at a
time. Worked dates turn a deeper blue as hours add up. A white ring marks today, with
mint shading during work. Hover for the daily total. Click a date to open Day or a month
name to open Month. **⌘T** brings you back to today.

- **Calendar** — The dark glass window opens in Week. Day and Week show work periods
  side by side where they overlap. Pinch to zoom or click a period for its times. Month
  groups work by task and day. **⌘W** closes the window while the timer keeps running.
  Reopen it from the Dock or the menu bar. Settings can hide the window at launch.
- **Timer** — A movable glass timer follows you across Spaces on each display. It shows
  the task name, local time, session and task total. Creating a task here starts it.
  Tasks added from the menu bar wait for **Play**. Starting one pauses any other task.
- **Breaks** — Pause directly from the task list or use the timer to pause or plan a break
  of 5 to 60 minutes. A cup slides into view and a blue fill advances behind the elapsed
  and allotted times. **Play** starts a fresh session. Settings can skip the choice.
- **Storage** — Stopwatch saves locally on changes and every active second. Quitting
  ends work or a break. The last task reopens paused with its readings intact.

## 27 December 2026

### Work by month and year

[Work sessions on the timeline][timeline150] showed individual sessions in Day and Week.
[Issue #151][i151] adds daily task totals in Month and shades worked dates in Year.
[Source at `e1775f7`][s151]

In **Month**, one colored row combines all sessions for a task on that date. The running
task stays first, with a mint outline and a **Live** label. Other tasks follow from longest
to shortest. On the 27th below, Calendar UI has 1 hour 42 minutes of work. The `+4` means
four more tasks are out of view. Hover over the date to read every name and duration.

![December with Calendar UI running on the 27th above Research and Prototype][c151month]

In **Year**, dates turn a deeper blue as work adds up, reaching full intensity at six hours.
Today keeps its white ring and turns mint while you work. Hover for the day’s total in
whole minutes. The shade includes partial minutes too. Sessions from 9 AM to 11 AM and
10 AM to noon add up to three hours here. The shared hour counts once.

![Year with blue circles behind worked dates and a mint circle inside today’s ring][c151year]

Both views split work at local midnight and update live totals every minute. Click a date
to open Day, or click a month name in Year to open Month.

- **Calendar** — The dark glass window opens in Week. Press **⌘1** through **⌘4** to switch
  views. Scroll or use the arrow keys to browse. **⌘T** returns to today. In Day and Week,
  pinch to zoom out or spread to zoom in. Overlapping sessions sit side by side. Click a
  session to see its times. Choose **Retry** if the calendar can’t load work.
- **Window** — **⌘W** closes the calendar and keeps the timer running. Reopen it from the
  Dock or choose **Show Main Window** in the menu bar. Turn off **Open main window on
  launch** in **Settings…** to start with just the timer and both icons.
- **Timer** — A glass timer follows you across Spaces on every display. Drag each one
  independently. The local clock sits beside the task name. Hover to read a long name.
  **Create Task** starts work from the empty timer. Tasks created in the menu bar list
  wait for **Play**. Starting work pauses any other task and begins a new session. Session
  and Task total advance together in `HH:MM:SS`.
- **Breaks** — The menu bar list pauses immediately. The timer offers a pause or a break
  of 5 to 60 minutes. Work continues until confirmation. During a break, a cup appears and
  blue fills the timer behind Elapsed and Allotted. Work stays paused until **Play**.
  Turn off **Offer breaks on pause** for an immediate pause.
- **Storage** — Stopwatch saves locally each active second, on changes and when quitting.
  **⌘Q** ends work or a break. If saving fails, choose **Retry** or **Quit Without Saving**.
  The last tracked task returns paused. Time while the app is closed adds no work.

### Work sessions on the timeline

[Timeline zoom][zoom142] let you browse an empty day or week. [Issue #150][i150]
adds work from this Mac to both views. Each block marks one session. Its height follows
the time grid as you zoom. The running session’s block shows a mint waveform and grows
to the white current-time line. [Source at `9a5dd6b`][s150]

![Week with overlapping sessions on Thursday and a live mint block on Sunday][c150week]

The sample history includes overlaps to show how equal-width lanes work. Stopwatch still
tracks one task at a time. Back-to-back sessions can use the same lane. A new session gets
a small label until it’s tall enough to hold its name. Click a block to see the full task
name, times and duration. If short sessions are hard to pick separately, one click lists
them in order.

![Day with Research, Writing and Review side by side above the running session][c150day]

- **Calendar** — The graphite window opens in Week. Use **⌘1** through **⌘4** to switch
  views, the arrow keys to move and **⌘T** to return to today. Pinch or spread over Day
  and Week to fit a full day or a single hour. Month and Year still show dates only.
  Choose **Retry** under the header if work history fails to load.
- **Window** — **⌘W** closes the calendar and leaves tracking active. Click the Dock icon
  or choose **Show Main Window** in the menu bar list to reopen it. Turn off **Open main
  window on launch** in **Settings…** to start with just the timer and both icons.
- **Timer** — A glass timer follows you across Spaces on each display. Drag each one
  independently. The local clock sits beside the task name. Hover to read a long name.
  **Create Task** starts work on the empty timer. The menu bar list adds tasks without
  starting them. **Play** starts a fresh session and pauses any other task. Session and
  Task total advance together in `HH:MM:SS`.
- **Breaks** — The list pauses immediately. The timer offers a pause or a break of
  5 to 60 minutes. Work continues until confirmation. During a break, a cup appears and
  blue fills the timer behind Elapsed and Allotted. Work stays paused until **Play**.
  Turn off **Offer breaks on pause** for an immediate pause.
- **Storage** — Stopwatch saves locally each active second, on changes and when quitting.
  **⌘Q** ends work or a break. If saving fails, choose **Retry** or **Quit Without Saving**.
  The last tracked task returns paused. Breaks and time while the app is quit add no work.

### Timeline zoom

The [graphite calendar][glass126] used fixed spacing between hours. [Issue #142][i142]
adds trackpad zoom in **Day** and **Week**. Spread two fingers to see one hour in detail.
Pinch to see more of the day, up to 24 hours. The time under the pointer stays in place
until the timeline reaches midnight. [Source at `fce083d`][s142]

At the closest zoom, one hour fills the grid below the dates. Short ticks mark the
minutes. Between the quarter hours, the grid shows a label every five minutes.

![One hour in Week, with five-minute labels and small ticks between them][c142hour]

Use **⌘+** and **⌘−** to zoom around the middle of the grid or **⌘0** to restore the
original spacing. Switch directly between Day and Week to keep the same scale and
position. Scroll with the trackpad or mouse wheel. In short windows, the calendar
shows fewer time labels and keeps every hour line. The white line in the full-day
view below marks 15:35 on Sunday.

![A full day fits below the fixed Week header in a compact window][c142day]

- **Calendar** — The dark gray glass window opens in Week by default. A white ring marks
  today. Choose a view with **⌘1** through **⌘4**, move through dates with the arrow keys
  and return with **⌘T**. Scroll through weeks in Month or whole years in Year. The
  calendar shows local dates and times, with no tracked sessions or external events.
- **Window** — **⌘W** closes the window and leaves tracking active. Click the Dock icon
  or choose **Show Main Window** in the menu bar list to reopen it. Turn off **Open main
  window on launch** in **Settings…** to start with the floating timer and both icons.
- **Timer** — Drag the glass timer separately on each display. It follows Spaces and shows
  the local clock beside the task name. Hover to read a long name. On the empty timer,
  **Create Task** starts work. The menu bar list adds tasks without starting them.
  **Play** starts a fresh session and pauses any other task. Session and Task total tick
  together in `HH:MM:SS`.
- **Breaks** — The list pauses immediately. The timer offers a pause or a timed break
  from 5 to 60 minutes. Work continues until confirmation. During a break, a cup appears
  and blue fills the timer behind Elapsed and Allotted. Work stays paused until **Play**.
  Turn off **Offer breaks on pause** for an immediate pause.
- **Storage** — Stopwatch saves locally each active second, on changes and when quitting.
  **⌘Q** ends work or a break. If saving fails, choose **Retry** or **Quit Without Saving**.
  The last tracked task returns paused. Breaks and time while the app is quit add no work.

### Graphite calendar

The [previous calendar][scroll141] used two rows for its controls, a solid background and
red time markers. [Issue #126][i126] fits the date, glass view switcher and navigation on
one line. The grid sits on translucent graphite glass in both system appearances. Saturday
and Sunday use the same text and background as weekdays. [Source at `1e8fda4`][s126]

A white ring marks today. In **Day** and **Week**, the hours start just below the dates.
Removing the empty all-day row gives the timeline more room. Here the white line marks
15:27 on Sunday.

![Week with Sunday the 27th outlined and the current time below the compact header][c126week]

The window keeps a minimum size of 970 × 632 points when the display has room. Even at
that width, both years fit beside the four view buttons and **Today**.

![The compact Week header spans December 2026 and January 2027 at minimum size][c126small]

- **Calendar** — Use **⌘1** through **⌘4** to switch views. Scroll through hours in Day
  and Week, weeks in Month or whole years in Year. Click a date to open Day or a month name in
  Year to open Month. Use the arrow keys to page through dates and **⌘T** to return to
  today. The calendar shows local dates and times only.
- **Window** — Stopwatch opens in Week by default. **⌘W** closes the window while the timer
  keeps running. Click the Dock icon or choose **Show Main Window** in the menu bar list
  to restore the same view. Turn off **Open main window on launch** in **Settings…** to
  start with just the timer and both icons.
- **Tasks** — Drag the floating timer independently on each display. The task name sits
  beside a 24-hour clock. Hover to read a long name. **Create Task** in the empty timer
  starts work. The menu bar list adds idle tasks. **Play** starts a fresh session and
  pauses any other task. Session and Task total advance together in `HH:MM:SS`.
- **Pauses and breaks** — The list pauses immediately. By default the timer keeps counting
  until you confirm a pause or a break of 5 to 60 minutes. A steaming cup slides out and blue
  fills the timer behind Elapsed and Allotted. Work stays paused after the fill reaches
  the end. Turn off **Offer breaks on pause** for a one-click pause on the timer.
- **Saving** — Stopwatch saves locally every active second, on changes and on quit.
  **⌘Q** ends the current session or break. If saving fails, choose **Retry** or
  **Quit Without Saving**. The last tracked task returns paused with its saved readings.
  Time away and breaks add no work.

### Scrolling calendar

The [previous calendar][dock139] scrolled through hours in Day and Week. [Issue #141][i141]
adds vertical trackpad and mouse wheel navigation to Month and Year.
[Source at `a3f693e`][s141]

In **Month**, six consecutive weeks slide under the weekday names. Stop between months
to see the end of one and the start of the next. The heading follows the month in the
middle of the grid. In **Year**, a swipe settles on a full year. A single wheel notch
moves one week in Month or one year in Year.

![Month showing the last three weeks of December 2028 and first three of January 2029][c141month]

Click a date to open Day or a month name in Year to open Month. The left and right
arrow keys and chevrons move by one day, week, month or year. **Today** returns to the
current local date. The dark calendar shows no tasks or events.

- **Main window** — Stopwatch opens in Week by default. Close the window with **⌘W** and
  keep tracking. Click the running Dock icon or choose **Show Main Window** from the
  menu bar task list to bring back the same view. Turn off **Open main window on launch**
  in **Settings…** to start with just the timer and the Dock and menu bar icons.
- **Widget** — A dark glass timer floats on each display across Spaces. Drag each copy
  separately. A 24-hour clock sits beside the task name. Hover to expand a long name.
  Session and Task total tick together in `HH:MM:SS`.
- **Tasks** — With no selection, both readings show `--:--:--` and **Play** is disabled.
  **Create Task** in the timer starts work. The task list adds idle tasks and shows
  their totals. **Play** starts a fresh session and pauses any other task. **Pause** in
  the list always pauses immediately.
- **Breaks** — By default, the widget keeps counting work until you confirm a pause or
  break. Set 5 to 60 minutes and click the small cup. A steaming cup slides out beside
  Elapsed and Allotted. **Reduce Motion** skips the slide and steam animation. Blue fills
  the timer until the allotted time runs out. Elapsed keeps counting until you resume
  or switch tasks. Turn off **Offer breaks on pause** in Settings to pause immediately
  next time. An open choice or break stays intact.
- **Saving** — Stopwatch saves locally on changes, every active second and on quit.
  **⌘Q** ends the current session or break. If saving fails, choose **Retry** or
  **Quit Without Saving**. At the next launch, the last tracked task is paused with its
  saved readings. Breaks and time away add no work.

### Dock and main window

The [previous version][optional138] opened the calendar only from **Calendar Demo** in
the task list. [Issue #139][i139] keeps Stopwatch in the Dock while it runs and opens
the main window by default. Close it with **⌘W** or the red button. Both icons stay
available and work or break time keeps counting. [Source at `743a6b2`][s139]

![Writing at three minutes this session and 13 total beside Show Main Window and Settings][c139menu]

Click the running Dock icon, reopen Stopwatch from Finder or choose **Show Main Window**
from the task list or **Window** menu. Each restores the same window and calendar view,
even after minimizing or hiding. **⌘Tab** leaves a closed window closed. The dark calendar
shows local dates by day, week, month or year, with no tasks or events. A fresh launch
starts in the current week and reuses the saved window size and position where possible.

Open **Settings…** from the task list or application menu, or press **Command-comma**.
Turn off **Open main window on launch** to start with only the timer and both icons.
**Offer breaks on pause** moved here from the task list and keeps its previous value.
Stopwatch remembers the switches independently on this Mac.

![Settings with Open main window on launch and Offer breaks on pause both enabled][c139settings]

- **Widget** — A dark glass timer floats on each display across Spaces. Drag each copy
  separately. A 24-hour clock sits beside the task name. Hover to expand a long name
  and scroll through it. Session and Task total tick together in `HH:MM:SS`.
- **Tasks** — With no selection, both readings show `--:--:--` and **Play** is disabled.
  **Create Task** in the timer starts work. The menu bar list adds idle tasks and shows
  each total. **Play** pauses any other task and starts a fresh session. **Pause** in
  the list always pauses immediately.
- **Breaks** — By default, work continues while you choose **Pause** or **Break** on the
  widget. Pick 5 to 60 minutes in five-minute steps and click the small cup to confirm.
  A steaming cup slides out on the left. **Reduce Motion** skips the slide and steam
  animation. Elapsed and Allotted replace the work readings. Blue fills the timer up
  to the allotted duration. Elapsed keeps counting until you resume or switch tasks.
  Turning off breaks makes the next widget pause immediate and preserves any open
  choice, duration slider or ongoing break.
- **Saving** — Stopwatch saves tasks and sessions locally on changes, each active second
  and on quit. **⌘Q** or **Quit** from the Dock or task list ends the current session or
  break. A failed save offers **Retry** or **Quit Without Saving**. Launching again shows
  the last tracked task paused with its saved readings. Breaks and time away add no work.

### Optional breaks

The [previous timer][slide127] always offered a break when you clicked **Pause**.
[Issue #138][i138] adds **Offer breaks on pause** to the menu bar list. It starts enabled.
Turn it off to pause work in one click on any display. Stopwatch remembers your choice on
this Mac. [Source at `5cc9f3c`][s138]

![Writing in progress with Offer breaks on pause enabled above Calendar Demo][c138on]

Here the switch is off. One click on the timer’s pause bars leaves Writing at three minutes
this session and 13 minutes in total. Both **Play** buttons can start the next session.

![Writing paused with both readings intact, Play available and the break switch off][c138off]

- **Timer** — A dark glass timer floats on every display across Spaces. Drag each copy
  independently. A 24-hour clock sits beside the task name. Hover to expand a long name
  and scroll to see more than four lines.
- **Tasks** — With no selection, both readings show `--:--:--` and **Play** is disabled.
  **Create Task** in the timer starts work. The menu bar list adds idle tasks and shows
  their totals. **Play** starts a fresh session and pauses any other task. Session and
  Task total tick together in `HH:MM:SS`. **Pause** in the list always pauses immediately.
- **Choosing a break** — With the switch on, the timer keeps counting while you choose
  **Back**, **Pause** or **Break**. Set 5 to 60 minutes in five-minute steps and click the
  small cup to start. Changing the switch preserves open choices, the selected duration
  and any break underway.
- **On break** — A steaming cup slides out on the left. **Reduce Motion** skips the slide
  and keeps the steam still. Elapsed and Allotted replace the work readings. The blue
  fill stops when full. Elapsed keeps counting until you resume or switch tasks.
  Breaks add no work.
- **Calendar Demo** — Open the resizable dark window from the list to browse local dates
  by day, week, month or year. It shows no tasks or events. Closing it leaves work running.
- **Saving and quitting** — Stopwatch saves locally each second, on changes and on quit.
  A failed save offers **Retry** or **Quit Without Saving**. Quit from the menu or the
  timer and reopen to see your last task paused with its saved readings. Time while
  closed adds nothing. If you’ve never started a task, the list returns with no selection.

### Sliding break cup

The [previous timer][names121] showed or hid the large cup in a single step.
[Issue #127][i127] makes the glass and steaming cup slide out together to the left over
240 milliseconds. Resume or switch tasks and they slide back. If you click **Play** partway
through, the cup reverses from that point. Tracking and the readings change immediately.
[Source at `29107b8`][s127]

These captures hold the sample break at six minutes out of 15. The readings and **Play**
stay in the same place as the cup slides out.

![Part of the white cup slides out to the left of the Design review timer][c127sliding]

![The full steaming cup beside the same six-minute reading, blue fill and Play button][c127open]

- **Timer** — A dark glass timer floats on every display across Spaces. A 24-hour clock sits
  beside the task name. Long names wrap onto two lines. Hover over the name to expand the
  header on that display. Scroll to read more than four lines. Move away to collapse it.
  **Reduce Motion** skips the header and cup animations and keeps the steam still.
- **Moving the timer** — Drag any copy by its header, readings or large cup. The extension adds
  92 points on the left. If a display has too little room, its timer shifts right just enough
  to fit. It returns when work resumes unless you dragged it.
- **Tasks** — With no task selected, the readings show `--:--:--` and **Play** is disabled.
  **Create Task** in the timer starts a new task. The menu bar list adds idle tasks and shows
  their totals. **Play** starts a fresh session and pauses any other task. Session and Task total
  tick together in `HH:MM:SS`.
- **Pauses and breaks** — **Pause** in the menu stops work immediately. The timer keeps counting
  while you choose **Back**, **Pause** or **Break**. Set 5 to 60 minutes in five-minute steps
  and click the small cup. Elapsed and Allotted replace the work readings. The blue fill stops
  when full. Elapsed keeps counting until you resume or switch. Breaks add no work.
- **Calendar Demo** — Choose it in the menu to browse local dates in Day, Week, Month or Year.
  The resizable dark window shows no tasks or events. Closing it leaves tracking unchanged.
- **Saving and quitting** — Stopwatch saves locally in the background each second, on changes
  and on quit. A failed save offers **Retry** or **Quit Without Saving**. **Quit** in the menu
  or **Quit Stopwatch** on the timer stops tracking while pending saves finish. Reopen to see
  the last tracked task paused with its saved readings. Time while closed adds nothing.
  If you’ve only created idle tasks, the list returns with no selection.

### Long task names on the timer

The [previous timer][calendar122] shortened long names in the middle and showed the full
name in a tooltip. [Issue #121][i121] gives the task name up to two lines beside the clock.
Short names stay on one line. Hover over a longer name to read it in larger type. Scroll
over the text if it takes more than four lines. [Source at `3647d8d`][s121]

In this example, the compact name identifies the engineering team. Hovering reveals
“in Berlin” at the end of the name. The 24-hour clock stays centered beside the text.
Session and Task total keep counting.

![Compact and expanded names at 16:42 with a three-minute session and 13 minutes total][c121names]

The same header opens during a break. The cup and blue fill remain visible.

![The full task name above six minutes elapsed and 15 minutes allotted for the break][c121break]

- **Timers** — A dark glass timer floats on each display across Spaces. Hovering expands
  only that copy, upward when there’s room or downward near the top edge. Move away from
  the name to collapse it. **Reduce Motion** skips the animation. Drag the name, readings
  or large cup to move the timer. VoiceOver announces the full name with the work readings.
- **Tasks** — With no task selected, both readings show `--:--:--` and **Play** is disabled.
  **Create Task** on the timer starts a named task. The menu bar list adds idle tasks
  and shows their totals. **Play** pauses any other task and starts a fresh session.
  Session and Task total tick together in `HH:MM:SS`.
- **Pauses and breaks** — **Pause** in the list stops work immediately. The timer keeps
  counting while you choose **Back**, **Pause** or **Break**. Set 5 to 60 minutes in
  five-minute steps and click the small cup. Elapsed keeps counting past Allotted until
  **Play** or a task switch. Breaks add no work.
- **Calendar Demo** — Open the resizable dark calendar from the menu. Browse local dates
  in Day, Week, Month or Year. The calendar shows no tasks or events. Closing it leaves
  tracking unchanged.
- **Saving and quitting** — Stopwatch saves locally each second, on task changes and on
  quit. A failed save offers **Retry** or **Quit Without Saving**. **Quit** in the list or
  **Quit Stopwatch** on the timer stops tracking while pending saves finish. Reopen to see
  the last tracked task paused with its saved readings. Time while closed adds nothing.
  A list of only idle tasks comes back without a selection.

### Calendar Demo

[Issue #122][i122] adds **Calendar Demo** above **Quit** in the [previous version’s][async108]
task menu. It opens a resizable dark window in Week. Choose it again to bring that window
forward or restore it after minimizing. Closing the window leaves tracking unchanged.
[Source at `a698fad`][s122]

![Writing runs while the menu offers Calendar Demo above Quit][c122menu]

![Week view with seven empty columns, muted weekends and a red line at the local time][c122week]

- **Calendar** — Switch between Day, Week, Month and Year with the centered buttons or
  **⌘1** through **⌘4**. The chevrons and arrow keys move one period at a time. **Today**
  or **⌘T** returns to the current local date. Scroll through the hours in Day or Week.
  Click a date to open Day or a month name in Year to open Month. The calendar stays empty
  of tasks, sessions, breaks and events. Stopwatch asks for no access to Apple Calendar.
- **Timers** — A dark glass timer floats on every display across Spaces. Drag each one
  independently. A local 24-hour clock sits beside the task name. With no selected task,
  both readings show `--:--:--` and **Play** is disabled.
- **Tasks** — **Create Task** on the timer starts a named task. The menu bar list adds
  idle tasks and shows their totals. **Play** starts a fresh session and pauses any other
  task. Session and Task total tick together in `HH:MM:SS`.
- **Pauses and breaks** — **Pause** in the list stops work immediately. The timer keeps
  counting while you choose **Back**, **Pause** or **Break**. Set 5 to 60 minutes in
  five-minute steps and click the cup. A steaming cup and blue fill mark the break.
  Elapsed keeps counting past Allotted until **Play** or a switch. Breaks add no work.
- **Saving and quitting** — Stopwatch saves locally each second, on task changes and on
  quit. A failed save offers **Retry** or **Quit Without Saving**. **Quit** in the list
  or **Quit Stopwatch** on the timer stops tracking while pending saves finish. Reopen
  to see the last tracked task paused with its saved readings. Time while closed adds
  nothing. A list of only idle tasks comes back without a selection.

## 26 December 2026

### Background saves

[Issue #108][i108] moves the [previous version’s][grdb107] database work off the UI thread.
The timer and task list keep responding during a slow save. Switch from Writing to Reading
after 8 seconds and quit 3 seconds later. Writing gets 8 seconds and Reading gets 3, even
if the first save was still pending. This update keeps the GRDB database and task history.
[Source at `fc95a9b`][s108]

The layout stays the same. This example from [the first version with saved tasks][saved74]
shows Writing running in the timer and task list.

![Writing at three minutes this session and 13 minutes total, with Reading at five minutes][c74before]

- **Timer** — A dark glass timer floats on every display across Spaces. Drag each copy
  independently. A 24-hour clock sits beside the task name. With no task selected, both
  readings show `--:--:--` and **Play** is disabled.
- **Tasks** — **Create Task** in the timer starts a named task. The menu bar list adds idle
  tasks and shows their totals. **Play** starts a fresh session and pauses any other task.
  Session and Task total tick together in `HH:MM:SS`.
- **Pause and break** — **Pause** in the menu stops work immediately. On the timer, work
  continues while you choose **Back**, **Pause** or **Break**. Set 5 to 60 minutes in
  five-minute steps and click the cup. A large cup and blue fill mark the break. Elapsed
  keeps counting past Allotted until **Play** or a switch. Breaks add no work.
- **Saving** — Stopwatch saves each new task, start and stop locally. It also saves every
  second. During a slowdown a save can cover several ticks. If many changes are waiting,
  task controls pause until there’s room. **Retry** keeps the original event time.
  **Quit Without Saving** discards changes since the last successful save.
- **Quit and reopen** — **Quit** in the menu or **Quit Stopwatch** on the timer stops
  tracking immediately. The timer shows the final, rounded work readings while pending
  saves finish. Quitting during a break shows the last work session and total. Reopen to
  see the last task paused at its saved readings. Time while closed adds nothing. If only
  idle tasks exist, the list returns with no selection.

### Local storage with GRDB

[Issue #107][i107] moves the [previous version’s][saved74] task and session tracking to GRDB.
The first launch starts with an empty task list. The old `stopwatch.sqlite` remains untouched.
New work goes into `tracking.sqlite` in the same Application Support folder. Subsequent
launches restore the new list and readings. [Source at `08afe1f`][s107]

The layout and controls are unchanged. This example from [the previous release][saved74]
shows the paused state after reopening a saved task.

![Writing paused with a three-minute session, a 13-minute total and Reading in the list][c74after]

- **Launch** — A dark glass timer floats on every display across Spaces. Drag each one
  independently. The header shows the selected task beside a 24-hour clock. With no tracked
  task, the readings show `--:--:--` and **Play** is disabled.
- **Start and switch** — **Create Task** in the timer starts a named task. The menu bar
  list creates idle tasks and shows their totals. **Play** starts a fresh session and pauses
  the previous task. Session and Task total tick together in `HH:MM:SS`.
- **Pause and break** — **Pause** in the list stops work immediately. On the timer it opens
  a choice while work continues. Choose **Pause**, return with **Back** or choose **Break**,
  set 5 to 60 minutes in five-minute steps and click the cup. A large cup and blue fill mark
  the break. Elapsed keeps counting past Allotted until **Play** or a task switch.
- **Save and reopen** — Stopwatch saves locally each second, on transitions and on quit.
  The last tracked task reopens paused at its last saved work session and total. Breaks and
  time while closed add no work. If only idle tasks exist, the list returns with no selection.
  A save failure offers **Retry** or **Quit Without Saving**.

### Saved tasks and sessions

[Issue #74][i74] keeps the task list and work readings across launches. The
[previous version][cup100] cleared them on quit. Stopwatch now saves work and breaks on
the Mac every second, at each transition and on quit. After an interruption it recovers
to the last successful save. [Source at `0ee979a`][s74]

At 09:18, Writing has a three-minute session and 13 minutes of work. Reading has five.

![Writing running at 09:18 with Pause buttons on the timer and in the list][c74before]

Five minutes later, both tasks have the same totals. Writing is paused and ready to play.

![Writing paused at 09:23 with the same three-minute Session and 13-minute Task total][c74after]

These 2× captures use the same sample tasks across two launches on a synthetic background.

- **Launch** — A dark glass timer floats near the top right of each display across Spaces.
  Drag each copy by its header, readings or large cup. A local 24-hour clock sits beside
  the task name. With no tracked task, both readings show `--:--:--` and **Play** is disabled.
- **Start** — Click **Create Task** beside the clock and enter a unique name. Return or
  the mint triangle starts it across displays. Session and Task total tick together in
  `HH:MM:SS`. **Play** starts a fresh session at zero and keeps the selected task’s total.
- **Task list** — Click the rings in the menu bar. **Create Task** or **New Task…** saves
  an idle task. **Play** starts it and ends any other session or break. **Pause** stops
  work immediately. The menu stays open until you click outside it or press Escape.
- **Stop or rest** — Click **Pause** on the timer. Work continues while you decide.
  Choose **Back** to keep working or **Pause** to stop. For a timed break, choose **Break**,
  set 5 to 60 minutes in five-minute steps and click the small cup.
- **Break** — A large steaming cup appears. Elapsed and Allotted replace the work readings.
  Blue fills the timer around **Play** and stays full as Elapsed counts past the limit.
  **Play** ends the break and starts work. Breaks never add to Task total.
- **Quit and reopen** — Choose **Quit** in the menu or **Quit Stopwatch** in the timer’s
  context menu. The last tracked task reopens paused with its last work session and total,
  even after a break. Time while closed adds nothing. If only idle tasks exist, the list
  returns with no selection.
- **Database protection** — A failed first setup can be retried. If the database cannot open
  safely, including when multiple hard links point to it, the app explains why and quits
  without replacing the file. A failed save offers **Retry** or **Quit Without Saving**.

### Steaming cup during breaks

[Issue #100][i100] adds a large white cup to the left of the [previous timer][glass82].
The cup appears the instant a break starts and stays visible after the allotted time.
The 92-point glass extension keeps the task, clock, readings and Play button in place
when there is room. At the left edge, the timer shifts just enough to fit and returns
when work resumes unless you dragged it. [Source at `f76e706`][s100]

![A large cup beside Writing five seconds into an hour-long break][c100start]

![Five minutes over the hour with the blue fill surrounding the clear Play button][c100over]

These 2× captures show a sample task on a synthetic background.

- **Launch** — A dark glass timer floats near the top right of each display across Spaces.
  Drag each copy independently by its header, readings or large cup. A 24-hour clock sits
  beside the task name. The readings start at `--:--:--` with **Play** disabled.
- **Start** — Click **Create Task** beside the clock and enter a unique name. Return or
  the mint triangle starts it across displays. Session and Task total tick together in
  `HH:MM:SS`. Each new session starts at zero and keeps the selected task’s total.
- **Task list** — Click the rings in the menu bar. **Create Task** or **New Task…** adds
  an idle task. **Play** starts it and ends any other session or break. **Pause** stops
  work immediately. The list stays open during task actions. Click outside it to dismiss it.
- **Stop or rest** — Click **Pause** on the timer. Work continues while you decide.
  Choose **Back** to keep working or **Pause** to stop. For a timed break, choose **Break**,
  set 5 to 60 minutes in five-minute steps and click the small cup.
- **Break** — Elapsed and Allotted replace the work readings. The blue fill travels
  around the **Play** circle and stays full as Elapsed counts past the limit. Steam
  moves in a four-second loop or stays still with **Reduce Motion**. Clicking the large
  cup leaves the break running. **Play** resumes work and removes the cup.
- **Quit** — Choose **Quit** in the list or **Quit Stopwatch** in the timer’s context
  menu. Quitting clears tasks, readings and breaks.

### Lighter glass in the task menu

[Issue #82][i82] gives the task list regular Liquid Glass and a lighter tint than the
[previous version][progress]. More of the colors behind the list show through. A darker
green fill behind the running task keeps its mint pause bars and total distinct over a
white document. The warning below the name field uses the same white text as task names.
[Source at `cec9bf7`][s82]

![A colorful window behind Writing at 13 minutes and Reading at 5 minutes][c82color]

![The same tasks over white with a darker row behind the mint total for Writing][c82white]

These 2× captures use sample tasks and synthetic backgrounds. We compared the glass with
a native macOS menu (`NSMenu`) in Dark Aqua. **Increase Contrast** darkens the glass and
**Reduce Transparency** gives the list an opaque background.

- **Launch** — A dark glass timer floats near the top right of each display across Spaces.
  Drag each copy independently. A 24-hour clock sits above Session and Task total.
  Both show `--:--:--` and **Play** is disabled until a task starts.
- **Start** — Click **Create Task** beside the clock and enter a unique name on one line.
  Return or the mint triangle starts it across displays. Escape or **×** cancels.
- **Tasks** — Click the rings in the menu bar. **Create Task** or **New Task…** adds an
  idle task at zero. **Play** starts a fresh session with that task’s own total. Switching
  tasks pauses the previous one and ends any break. The list stays open as you add,
  start or pause tasks. Click outside or press Escape to close it.
- **Pause** — Both work readings tick together in `HH:MM:SS`. **Pause** in the list stops
  work immediately. **Pause** on the timer opens a choice while work continues. Choose
  **Pause** again to stop or **Back** to stay in the current session.
- **Break** — Choose **Break**, set 5 to 60 minutes in five-minute steps and click the
  cup. Elapsed and Allotted replace the work readings. Blue fills the timer from left to
  right and stays full as Elapsed counts past the limit. **Play** starts a new session.
- **Quit** — Choose **Quit** in the list or **Quit Stopwatch** in the timer’s context
  menu. Quitting clears tasks, readings and any timed break.

### Elapsed and allotted break time

[Issue #98][i98] replaces the cup bubble beneath the [previous timer][picker] with two
large readings in the timer itself. **Elapsed** counts up from zero. **Allotted** shows
the duration you picked. The clock, task name, white **Play** button and divider stay in
place, even at the bottom of the screen. [Source at `072fbd3`][s98]

![Ten minutes into a 20-minute break with blue covering the left half, including Play][c98half]

![Elapsed reads 00:21:00 beside 00:20:00 with the blue fill at 100%][c98over]

These 2× captures use a sample task on a synthetic background. The blue fill moves from
left to right behind **Play** and the two readings. Once it reaches the right edge, it
stays full while Elapsed keeps counting. Stopwatch stays on break without an alert.

- **Launch** — A dark glass timer floats near the top right of each display and follows
  the active Space. Each shows 24-hour local time. Drag each copy independently.
- **Start** — Until a task starts, both readings show `--:--:--` and **Play** is disabled.
  Click **Create Task** beside the clock and enter a unique, nonblank name on one line.
  Return or the mint triangle starts it on every display. Escape or **×** cancels.
- **Tasks** — Click the rings in the menu bar. **Create Task** or **New Task…** adds an
  idle task at zero. The list stays open as you add, start or pause tasks. **Play** on
  another row ends any break and starts a fresh session with that task’s own total.
- **Track** — Session and Task total tick together under the task name in `HH:MM:SS`.
  **Pause** in the list stops work immediately. **Pause** on the timer opens a choice
  while work keeps counting. A second **Pause** freezes both readings. **Back** keeps
  the session running.
- **Break** — Choose **Break**, set 5 to 60 minutes in five-minute steps and click the
  cup. Work counts until that click. Elapsed and Allotted replace the two work readings.
  Click **Play** at any time to resume with a new session and the frozen task total.
- **Quit** — Choose **Quit** in the list or **Quit Stopwatch** in the timer’s context
  menu. Quitting clears all tasks, readings and any timed break.

### Choose a break duration

In the [previous version][tint], **Break** stopped work immediately. [Issue #75][i75]
adds a slider. Work keeps counting until you click the white cup beside **Back**.
[Source at `9ea0b59`][s75]

![Writing at 09:18 with Back, a white cup and 20 minutes selected on the 0–60 slider][c75]

This 2× capture shows the native timer on a synthetic background. The hollow mark at 0
and the dim first interval show where the scale begins. The first selectable mark is 5.

- **Launch** — The dark glass timer floats near the top right of each display across
  Spaces. Drag each copy independently. A 24-hour clock sits above Session and Task total.
  Until a task starts, both show `--:--:--` and **Play** is disabled.
- **Start** — Click **Create Task** beside the clock. Type a unique name and press Return
  or click the mint triangle. Escape or **×** cancels. The glass stays steady while you type.
- **Switch** — The menu bar rings open a list that stays open as you add idle tasks,
  start or pause them. **Play** starts a fresh session with the selected task’s own total.
  Switching tasks pauses the previous one and ends any break. Both work readings tick
  together in `HH:MM:SS` below the task name.
- **Pause** — The list’s **Pause** stops work immediately. The timer’s mint pause bars open
  **Break** and **Pause**. Choose **Pause** to freeze the readings without timing a break.
- **Plan** — **Break** opens at 5 minutes. Click or drag the slider to choose up to 60
  minutes in five-minute steps on all displays. The minutes stay at the right. **Back**
  returns from either choice directly to the running timer.
- **Confirm** — Click the cup to freeze the work readings and start a bubble at `00:00`
  below Session. It keeps counting past the selected duration. **Play** clears the bubble
  and starts the next session at zero.
- **Quit** — Choose **Quit** in the list or **Quit Stopwatch** in the timer’s context
  menu. Quitting clears tasks, readings and any timed break.

### Steady glass while naming a task

[Issue #96][i96] keeps the glass around the clock and both readings steady as you enter
a task name. In the [previous version][list], macOS brightened the glass whenever the timer
took keyboard focus. Now only the name field takes focus. The same timer stays visible when
you start the task or cancel. [Source at `397399b`][s96]

![Create Task beside the clock with disabled Play and dashed readings][c96idle]

![Writing in the focused field with the same glass tint around the clock and readings][c96entry]

These 2× captures show the timer on the same synthetic background. The outline around
**Writing** marks the active field. The mint triangle starts the task.

- **Launch** — Open Stopwatch to see a floating timer near the top right of each display.
  Each follows the active Space and shows 24-hour local time. Drag each copy independently.
  Inside the name field, dragging selects text.
- **Start** — Until a task starts, both readings show `--:--:--` and **Play** is disabled.
  Click **Create Task** beside the clock and enter a unique, nonblank name on one line.
  Return or the mint triangle starts it on every display. Escape or **×** cancels.
- **Plan** — Click the rings in the menu bar to open the task list. **Create Task** or
  **New Task…** lets you add an idle task at zero without changing the current selection.
  The list stays open as you add, start or pause tasks.
- **Track** — The task name sits above Session and Task total, which tick together in
  `HH:MM:SS`. **Play** starts a fresh session with the selected task’s own total. Switching
  tasks pauses the previous one and ends any timed break.
- **Stop** — **Pause** in the list freezes both readings immediately. On the timer, work
  continues until you choose **Pause** or **Break**. Only **Break** adds a cup bubble
  showing time away. **Back** keeps the session running.
- **Quit** — Choose **Quit** in the list or **Quit Stopwatch** in the timer’s context
  menu. Quitting clears all tasks, readings and any timed break.

### Control tasks without closing the list

[Issue #90][i90] keeps the list open through task actions. The [previous menu][steady]
started new tasks immediately and allowed clicks on task names to switch tasks. Now the
**Create** button adds an idle row. Only **Play** and **Pause** change tracking in the list.
[Source at `ac4c2c9`][s90]

![A saved Writing task at zero beside the unselected timer with dashed readings][c90idle]

![Writing keeps running while Planning is in the name field beside Create][c90create]

These 2× captures show native views with sample tasks on a synthetic background.
In the first, Writing is ready to start. In the second, Writing has reached 13 minutes
across sessions. Clicking **Create** adds Planning at zero while Writing keeps counting.

- **Launch** — Run `./install.sh` and open `~/Applications/Stopwatch.app` in Finder. A dark
  glass timer floats near the top right of each display across Spaces. Drag each copy
  independently. The 24-hour local clock stays above Session and Task total.
- **Plan** — Click the rings in the menu bar and choose **Create Task** or **New Task…**.
  Enter a unique, nonblank name on one line. **Create** or Return adds the task at
  `00:00:00` and leaves the current timer alone. **×** or Escape cancels the draft.
- **Start** — Until a task starts, the timer shows `--:--:--` and a disabled **Play**
  button. Click **Play** in a menu row, or use **Create Task** on the timer and press
  Return or the mint triangle to start a new task. All displays show the same task.
- **Track** — The running row has a mint highlight and **Pause** bars. Both readings
  tick together in `HH:MM:SS`. **Play** starts a fresh session and restores the chosen
  task’s total. Switching tasks pauses the previous one and ends any timed break.
- **Stop** — **Pause** in the menu freezes both readings immediately. On the timer,
  **Pause** opens a choice while work keeps counting. **Back** continues the session.
  **Pause** and **Break** freeze the readings. Only **Break** adds a cup bubble timing
  your break.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears tasks, readings and any timed break.

### Keep the timer visible after naming a task

[Issue #92][i92] fixed a flicker when leaving the [first task editor][first]. The timer
used to hide and reappear to return keyboard focus. It now releases focus in place on both
confirmation and cancellation. The [name field][c73entry] and [empty timer][c73] look the
same as before. [Source at `0ba01ed`][s92]

- **Launch** — Open Stopwatch to see a dark glass timer on each display. Drag each copy
  independently. Each follows the active Space and shows local time in `HH:mm`.
- **Name a task** — Click **Create Task** beside the clock and type a unique name. Return
  or the mint triangle starts it on every display. Escape or **×** restores **Create Task**,
  disabled **Play** and `--:--:--` in both readings.
- **Track** — Session and Task total tick together under the task name. The menu bar rings
  open the task list. Starting a new task or switching tasks pauses the previous one.
  Each task keeps its own total.
- **Stop** — Click **Pause** in the list or on the timer. Work continues until you choose
  **Break** or **Pause**. **Back** keeps the session going. A break adds a small timer
  beneath Session. **Play** starts a fresh session and clears any break.
- **Quit** — Choose **Quit** in the menu or **Quit Stopwatch** in the timer’s context
  menu. Quitting clears all tasks and readings.

## 25 December 2026

### Create Task on the timer

[Issue #73][i73] brought **Create Task** from the [empty menu][empty] to the timer header.
It replaces “No task selected”. Both readings now show `--:--:--` before the first task
starts. The greyed-out **Play** button can no longer create **Untitled** automatically.
You can still enter that name yourself. [Source at `6c88c8d`][s73]

![Create Task beside the clock and in the menu, with disabled Play and dashes below][c73]

![Writing in the task name field beside a mint Start triangle and a white Cancel cross][c73entry]

These 2× captures show the native views on a synthetic background. The sample clock reads
`09:18`. In the second image, **Writing** is still a draft. Pressing Return starts both
readings at `00:00:00` and replaces the grey triangle with mint pause bars.

- **Launch** — Run `./install.sh` and open `~/Applications/Stopwatch.app` in Finder. A dark
  glass timer floats near the top right of each display across Spaces. Drag each copy
  independently. Within the name field, dragging selects text.
- **Start** — Click **Create Task** beside the clock or in the menu under the rings. Type a
  unique, nonblank name on one line. Press Return, click the mint triangle on the timer
  or click **Start** in the menu. **×** or Escape cancels. Starting the first task clears
  any other drafts and shows that task on every display.
- **Track** — The 24-hour local clock and task name sit above Session and Task total.
  Both readings tick together in `HH:MM:SS`. The [running task][c72] has a mint highlight
  and **Pause** bars in the menu. **New Task…** adds another task. Choosing a different
  task pauses the old one and starts a fresh session with the chosen task’s own total.
- **Stop** — Click **Pause** on the timer or in the menu. Work counts while you choose.
  **Back** continues the session. **Break** and **Pause** freeze both readings. Only
  **Break** adds a cup bubble timing your break. **Play** starts a fresh session.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears tasks, readings and any timed break.

### Create Task in the empty menu

[Issue #81][i81] replaced “No tasks yet” and the separate **New Task…** command in the
[previous menu][rings] with one outlined **Create Task** button under **Tasks**.
Once there’s a task, the menu shows **Time spent** and **New Task…**.
[Source at `58c4d55`][s81]

![The empty Tasks menu with one outlined Create Task button above Quit][c81]

This 2× view shows the native timer and menu on a synthetic background. The sample clock
reads `09:18`. No task is selected and both readings are zero.

- **Launch** — Run `./install.sh` and open `~/Applications/Stopwatch.app` in Finder. A dark
  glass timer floats near the top right of each display across Spaces. Drag any copy
  independently. Every copy shows the same task and 24-hour local clock above Session
  and Task total.
- **Start** — Click the rings in the menu bar and choose **Create Task**. Type a unique
  name in place of the button. Click **Start** or press Return to begin. Click **×** or
  press Escape to cancel. With an empty list, **Play** on the timer starts **Untitled**.
- **Switch** — A mint highlight and **Pause** bars mark the running task in the menu.
  Choose another task to pause the current one and start a fresh session at zero.
  Both `HH:MM:SS` readings tick together. Each task keeps its own total.
- **Stop** — Click **Pause** on the timer or in the menu. Work counts while you choose.
  **Back** continues the session. **Break** and **Pause** freeze both readings. Only
  **Break** adds a cup bubble timing your break. **Play** starts a fresh session.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears tasks, readings and any timed break.

### Rings and beam in the menu bar

[Issue #72][i72] replaced the timer symbol in the [previous version][always] with the rings
and beam from the [app icon][icon]. The outer ring represents the task total. Four segments
on the inner ring represent sessions. macOS tints the icon to suit the menu bar, including
when you select it. [Source at `9ff315f`][s72]

![The rings and beam enlarged, then shown on light and dark menu bars][c72detail]

The close-up shows the 18-point icon in its normal and selected states on simulated
light and dark menu bars.

![The selected menu bar icon above the task list, with Writing highlighted beside the timer][c72]

This 2× view shows the native timer and task menu with sample tasks on a synthetic background.
At `09:18`, the current Writing session has reached three minutes. Writing has 13 minutes
in total and Reading has five.

- **Launch** — Run `./install.sh` and open `~/Applications/Stopwatch.app` in Finder. A dark
  glass timer floats near the top right of each display across Spaces. Drag the header,
  controls or break bubble to move that copy. Click the rings in the menu bar to see tasks.
- **Start** — Each launch starts with an empty list and zero readings. Click **Play** to
  start **Untitled**, or choose **New Task…** in the menu, enter a unique name and click
  **Start**. A mint highlight and **Pause** bars mark the running task.
- **Track** — The task name and 24-hour local clock sit above Session and Task total.
  Both readings tick together in large `HH:MM:SS` digits. Choose another task to pause
  the current one and start a fresh session at zero. Each task keeps its own total.
- **Stop** — Click **Pause** on the timer or in the menu. Work counts while you choose.
  **Back** continues the session. **Break** and **Pause** freeze both readings. Only
  **Break** adds a cup bubble timing your break. Click **Play** to start a new session.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears tasks, readings and any timed break.

### Local time in every state

[Issue #84][i84] removed **Show Clock** from the [previous task menu][edges]. The clock
now stays beside the task name on every display, even if you hid it in an earlier version.
It shows 24-hour local time in `HH:mm` and updates each minute, on wake and when the system
time or time zone changes. [Source at `23a7044`][s84]

![09:18 beside Writing in the header, with New Task and Quit below the task list][c84]

This 2× capture shows the native views with sample tasks on a synthetic background. At
`09:18`, the Writing session has reached three minutes. Writing has 13 minutes in total
and Reading has five.

- **Launch** — Run `./install.sh` and open `~/Applications/Stopwatch.app` in Finder.
  A dark glass timer floats near the top right of each display across Spaces. The stopwatch
  icon opens the menu. Drag the header, controls or break bubble to move a timer. It follows
  the pointer as soon as you drag back from a screen edge.
- **Start** — Each launch starts with an empty task list and two zero readings. Click
  **Play** to start **Untitled**, or choose **New Task…** in the menu, enter a unique
  name and click **Start**. A mint highlight and **Pause** bars mark the running task.
- **Track** — Session and Task total tick together in large `HH:MM:SS` digits below the
  clock and task name. Choose another task to pause the old one and start a fresh session
  at zero. Each task keeps its own total. Completed sessions round to the nearest second,
  with halves rounding up.
- **Stop** — Click **Pause** in the menu or on the timer. The clock stays visible and
  work continues while you choose. **Back** keeps the session going. **Pause** and
  **Break** freeze both readings. Only **Break** adds a cup bubble timing your break.
  Click **Play** or switch tasks to start a new session.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears tasks, work readings and any timed break.

### Dragging at screen edges

[Issue #79][i79] fixed a delay when dragging the timer back from a screen edge. In the
[previous version][menu], moving the pointer another 32 points after the timer reached
the edge meant dragging it back those 32 points before the timer followed. Now the first
point back moves the timer one point inward, even at a corner.
[Source at `17c983e`][s79]

The [timer and task menu][c78color] look the same. To try the change, drag the timer to
an edge, keep moving the pointer a little farther, then reverse without releasing.

- **Launch** — Run `./install.sh` and open `~/Applications/Stopwatch.app` in Finder.
  A dark glass timer floats near the top right of each display across Spaces. Drag any
  part of the timer to move that copy independently. The stopwatch icon opens the menu.
- **Start** — Each launch starts with an empty task list. Click **Play** to start
  **Untitled**, or choose **New Task…** in the menu, enter a unique name and click
  **Start**. The running task has a mint highlight and **Pause** bars in the menu.
- **Track** — The task name and optional 24-hour clock sit above Session and Task total.
  The two `HH:MM:SS` readings tick together. Choose a different task in the menu to pause
  the old one and start a fresh session for the new one. Each task keeps its own total.
- **Stop** — Click **Pause** in the menu or on the timer. Work continues while you decide.
  **Back** keeps the session going. **Pause** and **Break** freeze both readings, and
  **Break** adds a small cup bubble counting the time away. **Play** starts a new session.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears tasks, work times and breaks. Stopwatch remembers
  the **Show Clock** setting.

### Task menu contrast

[Issue #78][i78] darkened the [task switcher][tasks] over bright windows. A translucent
backing keeps white labels, mint running time and name warnings legible. **Increase Contrast**
darkens it further. **Reduce Transparency** makes it opaque. [Source at `f6dd985`][s78]

![Writing highlighted in the task list over a light document beside the timer][c78]

This 2× capture shows the native views with sample tasks on a light background. The
[same menu over color][c78color] still picks up the hues underneath.

- **Launch** — Run `./install.sh` to build or update `~/Applications/Stopwatch.app` and
  open it in Finder. A dark glass timer appears at the top right of each display and a
  stopwatch icon appears in the menu bar. Launching the app leaves it out of the Dock.
- **Display** — The task name and optional 24-hour clock sit above Session and Task total.
  Both readings use large `HH:MM:SS` digits. Toggle **Show Clock** in the menu to hide
  or show local time. Each display shares the task and readings across Spaces. Drag the
  header, controls or bubble to move that display’s timer.
- **Tasks** — Each launch starts with an empty list and zero readings. Click **Play**
  to start **Untitled**, or open the menu and choose **New Task…**. Enter a unique name
  and click **Start**. The mint row shows the running task. Choose another name or
  **Play** to pause the old task and start the chosen one immediately.
- **Time** — Each session starts at zero and adds to just the selected task’s total.
  The readings tick together. Completed sessions round to the nearest second, halves up.
  Click **Pause** in the menu or on the timer. Work continues while you choose. **Back**
  keeps the session going. **Pause** and **Break** freeze both readings. Only **Break**
  times the break in a small cup bubble. Click **Play** or switch tasks to start again.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears tasks, readings and any timed break. Stopwatch
  remembers the Show Clock setting.

### Task switching

[Issue #71][i71] added a task list to the menu bar and moved the clock into the timer’s
header. The [previous app][icon] had one total for all work since launch. Stopwatch now
keeps time for each task separately and shows the selected task above its readings.
[Source at `4787a9d`][s71]

![Writing on the timer and the highlighted Writing row above Reading in the task list][c71]

This 2× capture shows the app views with sample tasks and local time on a synthetic
background. After 10 minutes of Writing, 5 of Reading and 3 more of Writing, the current
session shows `00:03:00`. Writing has `00:13:00` and Reading has `00:05:00`.

- **Install** — Run `./install.sh` to build or update `~/Applications/Stopwatch.app`.
  Open the app in Finder. The app uses a timer icon in the menu bar and stays out of the Dock.
- **Display** — A dark glass timer opens near the top right of every display. The task
  name and optional local clock in 24-hour `HH:mm` sit above Session and Task total.
  Both readings use 40 pt `HH:MM:SS` digits. Hiding the clock centers the name.
- **Start** — Each launch begins with an empty list and zero readings. Click **Play** to
  start **Untitled**, or click the menu bar icon and choose **New Task…**. Enter a unique
  name and click **Start**. The running row has a mint highlight and **Pause** bars.
- **Switch** — Click a different name or its **Play** button in the menu. Stopwatch pauses
  the old task and starts the chosen one immediately. Each session begins at zero and adds
  to just that task’s total. Both readings tick together. Completed sessions round to the
  nearest second, with halves rounding up.
- **Pause or take a break** — Click **Pause** in the menu or on the timer. Work keeps
  counting while you choose. **Back** continues the session. **Break** and **Pause**
  freeze both readings. Only **Break** times the break in a small cup bubble. Click
  **Play** or switch tasks to dismiss the bubble and start a fresh session.
- **Position** — Every display shares the task and readings across Spaces. Drag the
  header, controls or bubble to move that display’s timer independently.
- **Quit** — Choose **Quit** in the menu or right-click the timer and choose
  **Quit Stopwatch**. Quitting clears all tasks and readings, including any timed break.
  Stopwatch remembers the Show Clock setting.

## 24 December 2026

### App icon

[Issue #56][i56] gave the [locally installed app][install] its own icon in Finder and on
any Dock shortcut you add. The mint segments represent individual sessions. A beam crosses
the last segment and reaches the outer edge of the blue ring for Total. [Source at `6d80e29`][s56]

![Stopwatch app icon with a mint beam crossing a segmented mint ring and a continuous blue ring][c56]

The [sample views][c50] show the timer before a session, during work and on a break.

- **Install** — Run `./install.sh` to build or update `~/Applications/Stopwatch.app`.
  It leaves a running copy alone. Open Stopwatch in Finder. Launching it doesn’t add it
  to the Dock. The menu bar still shows a small timer symbol.
- **Display** — A dark glass capsule near the top right of every display shows Session and
  Total in `HH:MM:SS`. A separate clock above it shows local time in 24-hour `HH:mm`.
  Toggle **Show Clock** in the menu bar. Stopwatch remembers the setting.
- **Tracking** — Click **Play** to start a new session and add its time to Total. Click
  **Pause** to reveal Back, Break and Pause. Work keeps counting until you choose.
  Back continues the session. Break and Pause round Session to the nearest second and freeze
  both readings. Break also shows time away in a cup bubble until the next Play.
- **Position** — All displays share the readings across Spaces. Drag any capsule to move
  the group on that display.
- **Quit** — Choose **Quit** in the menu bar or right-click a capsule and choose
  **Quit Stopwatch**. Quitting clears Session, Total and any timed break.

### Local installation

[Issue #54][i54] added `./install.sh` to build or update `~/Applications/Stopwatch.app` on
this Mac. [Open it in Finder](README.md#run-the-timer) after installing. The installer never
launches the timer and stops if the installed copy is running. [Source at `08932f1`][s54]

The screen and controls match the [local time snapshot][clock] and its [sample views][c50].

- **Display** — A dark glass timer near the top right of each display shows Session and
  Total in `HH:MM:SS`. A separate clock above it shows local time in 24-hour `HH:mm`.
  Toggle **Show Clock** in the menu bar. Stopwatch remembers the setting.
- **Tracking** — Click **Play** to start a new session and add its time to Total. Click
  **Pause** to reveal Back, Break and Pause. Work keeps counting until you choose.
  Back keeps the session running. Break and Pause freeze both readings, rounding the session
  to the nearest second. Break also shows time away in a small bubble until the next Play.
- **Position** — Every display shares the readings across Spaces. Drag any capsule to move
  the group on that display.
- **Quit** — Choose **Quit** in the menu bar or right-click a capsule and choose
  **Quit Stopwatch**. Quitting clears Session, Total and any timed break.

### Local time

[Issue #50][i50] added an optional clock to the [Break or Pause timer][choice]. It shows
local time alongside your work readings and stays visible when the choices replace them.
The menu bar icon now offers **Show Clock** and **Quit**. [Source at `add1c7a`][s50]

![Local time when ready, running, choosing and on break, then paused with the clock on and off][c50]

These views use a sample local time of `16:42` on a synthetic background on macOS 27.3.1
at 2×. The middle row shows the choice and a break timed at `05:12`. The bottom row shows
how hiding the clock leaves the paused Session at `00:45:20` and Total at `02:15:20`.

- **Clock** — A 129 × 54 pt capsule sits 7 pt above the left edge of the main timer.
  Its 32 pt Regular digits show local time in 24-hour `HH:mm`. The clock updates every
  minute, on wake and when the system time or time zone changes. **Show Clock** starts
  checked, applies to all displays and remembers your choice across launches.
- **Display** — The 470 × 82 pt main capsule shows Session and Total side by side in
  40 pt `HH:MM:SS` digits. The clock, timer and 120 × 40 pt break bubble all use dark
  glass with white text in both system appearances. VoiceOver reads local time separately.
- **Controls** — Click the white **Play** triangle to start a new session. Click the mint
  **Pause** bars to reveal **Back**, **Break** and **Pause**. Work continues until you
  choose Break or Pause. Back restores the readings and continues the same session.
- **Tracking** — Both choices round Session to the nearest second, with halves rounding up,
  add that duration to Total and freeze both readings. Only Break shows a cup below Session
  counting up in `MM:SS`, then `HH:MM:SS` after an hour. Play dismisses it, resets Session
  and resumes Total. Both tick together.
- **Position** — Each timer starts at the top right of its display and follows the active
  Space above ordinary windows. All copies share the readings. Drag any piece to move just
  that display’s group. It shifts at the top or bottom edge to keep the bubbles visible.
  Clicking the clock leaves tracking alone.
- **Quit** — Choose **Quit** in the menu bar or Control-click or right-click a capsule
  and choose **Quit Stopwatch**. Quitting clears the work readings and any timed break.

### Break or Pause

[Issue #44][i44] added a choice to the [dark glass timer][dark]. Previously, clicking
anywhere on a running timer started a break. Now only the visible buttons change the timer.
You can end a session without timing your break or return to work without ending the session.
Fine edge highlights mark each button. [Source at `ecf1add`][s44]

![Ready, running, choosing, back to work, on a timed break and paused without a bubble][c44]

Opening the choice at `00:45:15` and clicking **Back** five seconds later reveals that
Session has advanced to `00:45:20`. The bottom row compares stopping at that moment
with **Break** and **Pause**. Total holds at `02:15:20` in both. Only Break shows the
cup bubble at `05:12`. We staged these times on a synthetic background on macOS 27.3.1 at 2×.

- **Display** — The 470 × 82 pt capsule shows Session and Total in 40 pt `HH:MM:SS` digits.
  A white play triangle means ready to start. Mint pause bars mean work is running. The
  main capsule and the 120 × 40 pt break bubble keep the same dark glass and thin highlight
  in both system appearances. White text has less contrast over bright windows.
- **Controls** — Click the round **Pause** button to replace the readings with a mint Back
  arrow, **Break** with a white cup on the left and **Pause** on the right. Only the button
  under the pointer brightens. Reduce Motion makes that change instant. Work keeps counting
  until you choose Break or Pause. Back restores the readings without changing the clock.
- **Tracking** — Both choices round Session to the nearest second, with halves rounding up.
  Total adds that same duration. Both readings freeze. A break counts up from zero in
  `MM:SS`, then `HH:MM:SS` after an hour. A pause has no clock. Click **Play** to
  start a new session at zero and continue Total. The work readings tick together.
- **Position** — Each display starts with its own timer at the top right. It floats above
  ordinary windows and follows the active Space. All displays share the readings and
  controls. Drag a button, reading, bubble or the surrounding glass to move that copy
  independently. Clicking a reading or bubble does nothing. Near the bottom edge, the
  timer lifts just enough to fit the bubble.
- **Quit** — Choose **Quit** from the Stopwatch menu bar icon, or Control-click or right-click
  the timer and choose **Quit Stopwatch**. Quitting closes all copies and clears all times.

### Dark glass

[Issue #41][i41] brought the dark glass chosen in the [volume bubble study][study] to both
the main timer and the [break bubble][breaks]. The overlay keeps its Dark Aqua appearance
when macOS switches modes. A thin highlight follows the top and bottom edges of both
capsules, fading at the sides. Removing the main timer’s black backing lets more background
color show through. [Source at `2580ee2`][s41]

![Dark glass timer at zero, running, paused for 05:12 and starting a new session][c41]

The top row shows the timer at launch and after 45 minutes 20 seconds of work. The bottom
row shows a break and the next session. Total holds at `02:15:20` across the break. We
staged these readings on a synthetic background on macOS 27.3.1 at 2×. The test app used
Light Mode while the timer panels stayed in Dark Aqua.

White text has less contrast on light backgrounds. In the study, the selected C3 design
measured 2.95:1 over a white document. Increase Contrast adds a darker backing to both
pieces. Reduce Transparency makes that backing opaque.

- **Display** — A 470 × 82 pt glass capsule shows Session and Total in 40 pt `HH:MM:SS`
  digits. A white triangle means ready, a waveform on mint means running and amber pause
  bars mark a break. The 120 × 40 pt glass bubble shows a cup and `MM:SS` beneath Session,
  switching to `HH:MM:SS` after an hour.
- **Position** — Each display starts with its own timer at the top right. It floats above
  ordinary windows and follows the active Space. Drag either piece to move just that copy.
  At the bottom edge the capsule lifts to make room for a break.
- **Tracking** — Click anywhere on either piece to control all displays. A pause rounds the
  session to the nearest second, with halves rounding up. Total adds that same duration.
  Both readings freeze while the break counts up from zero. Starting again hides the bubble,
  resets Session and continues Total. Both tick together across all connected displays.
- **Quit** — Choose **Quit** from the Stopwatch menu bar icon, or Control-click or right-click
  the timer and choose **Quit Stopwatch**. Quitting clears all readings and closes every copy.

### Break timer

[Issue #36][i36] added a clear glass bubble to the [synchronized timer][sync]. When work
pauses, a cup and elapsed time appear under Session. The bubble overlaps the lower edge and
disappears as soon as the next session starts. [Source at `d59a5de`][s36]

![Running at 00:45:20, paused with a cup at 00:00 and 05:12, then a new session at zero][c36]

The top row shows a session at 45 minutes 20 seconds and the start of a break. The bottom
row shows the same session 5 minutes 12 seconds into the break, then a new session at zero.
Total stays at `02:15:20` throughout. We staged these times on a synthetic background in
Dark Aqua on macOS 27.3.1 at 2×.

- **Display** — The 470 × 82 pt glass capsule shows Session and Total in 40 pt `HH:MM:SS`
  digits. A white play triangle means ready, a waveform on mint means running and pause
  bars on amber mark a break. The 120 × 40 pt bubble shows `MM:SS` for the first hour of
  a break, then `HH:MM:SS`.
- **Position** — Each display starts with its own capsule at the top right. It floats above
  ordinary windows and follows the active Space. Drag either piece to move just that copy
  within its screen. At the bottom edge, the capsule lifts as needed to fit the bubble.
- **Tracking** — Click either piece on any display to control all copies. Pausing rounds
  Session to the nearest second, with halves rounding up. Total includes the same rounded
  session. Both work times stay fixed while the break counts up from zero. Starting again
  resets Session and continues Total. They tick together. Changing displays preserves the times.
- **Quit** — Choose **Quit** from the Stopwatch menu bar icon, or Control-click or right-click
  the timer and choose **Quit Stopwatch**. Quitting closes every copy and clears all times.

### Synchronized readings

[Issue #38][i38] changed how Stopwatch counts completed sessions. The [previous version][watch]
carried fractions of a second forward, so Total could tick before Session. Both readings now
advance at the same instant. [Source at `1f8df76`][s38]

Pause after 10.75 seconds, then start again. Each pair shows **Session / Total** in seconds.

| Moment | Previous | Synchronized |
| --- | --- | --- |
| Pause | 10 / 10 | 11 / 11 |
| Start again | 0 / 10 | 0 / 11 |
| After 0.25 seconds | 0 / 11 | 0 / 11 |
| After 1 second | 1 / 11 | 1 / 12 |

- **Display** — A 470 × 82 pt glass capsule shows Session and Total side by side in 40 pt
  `HH:MM:SS` digits. A white play triangle means ready, a waveform on mint means running and
  pause bars on amber mean paused.
- **Position** — Each display starts with its own capsule at the top right. It floats above
  ordinary windows across Spaces. Drag anywhere to move just that copy. Connecting or
  disconnecting displays preserves both readings.
- **Tracking** — Click any capsule to start or pause every copy. Pausing rounds Session to the
  nearest second, with halves rounding up. Total adds the same rounded duration. Both readings
  freeze during breaks. Starting again resets only Session. Both tick after one full second.
- **Quit** — The Stopwatch menu bar icon offers **Quit**. Control-click or right-click a
  capsule for **Quit Stopwatch**. Quitting closes all capsules and clears both times.

### Stopwatch

[Issue #33][i33] renamed Time Tracker to **Stopwatch** and the repository to
`verrchu/stopwatch`. The app keeps the [two readings][dual] and their controls.
`./run.sh` now opens `dist/Stopwatch.app`. [Source at `737f733`][s33]

![Quit Stopwatch below a paused capsule with Session at 00:02:00 and Total at 00:12:00][c33]

We opened the capsule’s context menu with sample times on a synthetic background in Dark Aqua
on macOS 27.3.1 at 1×.

- **Display** — A 470 × 82 pt glass capsule shows **Session** on the left and **Total** on the
  right in 40 pt `HH:MM:SS` digits. A white play triangle means ready, a waveform on mint means
  running and pause bars on amber mean paused.
- **Position** — Each display starts with a capsule at the top right. It floats above ordinary
  windows across Spaces. Drag anywhere to move just that copy.
- **Tracking** — Click anywhere on any capsule to start or pause every copy. A pause freezes
  both readings. Starting again resets Session to zero. Total counts all running time since
  launch, including fractions of a second. Connecting or disconnecting displays keeps both times.
- **Quit** — The menu bar icon identifies the app as **Stopwatch** and offers only **Quit**.
  Control-click or right-click a capsule for **Quit Stopwatch**. Quitting closes all capsules
  and clears both times.

### Session and total

[Issue #29][i29] added **Session** alongside the [compact timer’s][compact] accumulated
**Total**. The glass capsule grew from 264 × 67 to 470 × 82 pt so both readings could keep
the original 40 pt digits. [Source at `868cd72`][s29]

![Ready, paused at ten minutes, restarted at zero, then two minutes with twelve in total][c29]

The top row shows the timer at launch and paused after ten minutes. The bottom row shows
the next start after a five-minute break and the same session two minutes later. We staged
these times on a synthetic background in Dark Aqua on macOS 27.3.1 at 1×.

- **Display** — One glass capsule shows the current session on the left and the total since
  launch on the right, both in `HH:MM:SS`. A white play triangle means ready, a waveform on
  mint means running and pause bars on amber mean paused.
- **Position** — Each display starts with one capsule at the top right. It floats above
  ordinary windows across apps and Spaces. Drag anywhere to move just that copy.
- **Tracking** — Click anywhere on any capsule to control every display. Pausing holds both
  readings. Each start resets the session to zero and continues the total, including fractions
  of a second. Connecting or disconnecting displays leaves both readings intact.
- **Quit** — Choose **Quit** from the timer icon in the menu bar. You can also Control-click or
  right-click any capsule and choose **Quit Time Tracker**. Quitting clears both readings and
  closes every capsule.

### Compact timer

[Issue #22][i22] replaced the separate button below the time in the [menu bar version][bar]
with a single 264 × 67 pt glass capsule. Its symbol shows the current state even when the time
still reads `00:00:00`. [Source at `4b03931`][s22]

![Ready at zero with a play triangle, then a waveform and pause bars both at 00:24:18][c22]

We staged these three views on a synthetic background in Dark Aqua on macOS 27.3.1 at 2×.

- **Display** — Every screen shows large, light `HH:MM:SS` digits beside a white play triangle
  when ready, a waveform on mint when running or pause bars on amber when paused.
- **Position** — Each capsule starts at the top right of its display and floats above ordinary
  windows across apps and Spaces. Drag anywhere on one capsule to move just that copy.
- **Tracking** — Click the symbol, digits or glass on any display to start, pause or resume one
  shared session. Pausing preserves fractions of a second. Dragging a capsule and connecting
  or disconnecting displays leave the session intact.
- **Quit** — Choose **Quit** from the timer icon in the menu bar. You can also Control-click or
  right-click a capsule and choose **Quit Time Tracker**. Both routes clear the session.

### Menu bar icon

[Issue #23][i23] added a timer icon to the macOS menu bar. You can now quit the
[shared timer][shared] without finding a floating panel. [Source at `8c24fd2`][s23]

![Time Tracker’s menu shows only Quit and its ⌘Q shortcut][quit]

- **Display** — A rounded glass panel on each display shows large, light `HH:MM:SS` digits
  above one button. The menu bar icon opens a menu with a single command, **Quit**.
- **Position** — Each panel starts at the top right of its screen. Drag the time to move
  that panel independently. It stays above ordinary windows across apps and Spaces.
- **Tracking** — **Start**, **Stop** and **Resume** control one session from any display.
  The timer keeps fractions of a second across pauses. Connecting or disconnecting screens
  and opening or dismissing the menu leave the session intact.
- **Quit** — Choose **Quit** in the menu bar or Control-click the time and choose
  **Quit Time Tracker**. Either command closes all panels and clears the session.

### Shared timer

[Issue #21][i21] put a copy of the [stacked timer][stack] on each display. All panels share
one stopwatch, so starting on one screen and stopping on another records one interval.
[Source at `94cca3c`][s21]

![Both displays show 00:24:18 and Resume, with each timer in a different position][screens]

These crops show the same paused session on the built-in and external displays at a common 1×
scale. We staged the positions and used sample time over synthetic backgrounds.

- **Display** — Each screen in an extended desktop shows a rounded glass panel with large,
  light `HH:MM:SS` digits above a single button.
- **Position** — Each panel starts at the top right. Drag its time within its display without
  moving the others. The panels float above ordinary windows and stay visible across Spaces.
- **Tracking** — **Start**, **Stop** and **Resume** on any panel update every display. The timer
  keeps fractions of a second across pauses. Connecting or disconnecting a screen leaves the
  session intact. Control-click the time and choose **Quit Time Tracker** to clear it.

## 23 December 2026

We captured each revision’s native timer on macOS 27.3.1 in Dark Aqua at 2×, with sample times
on a synthetic background. Rows of three show one timer ready, running and paused, left to right.

### Stacked timer

[PR #18][p18] replaced the [304 × 45 pt movable capsule][move] with a 240 × 117 pt panel.
The digits grew from 23 to 44 points and the button moved below them. [Source at `03432da`][s18]

![Large whole-second displays above Start, Stop and Resume in three views of the timer][stacked]

- **Display** — A rounded glass panel without a window shadow shows `HH:MM:SS` in large, light
  digits above a centered button.
- **Position** — Drag the time to move the panel. It stays above ordinary windows across Spaces
  and returns to the top right on the next launch.
- **Tracking** — One button starts, stops and resumes a session. The timer shows whole seconds
  and counts fractions across pauses. Two half-second runs add up to `00:00:01`.
  Control-click the time and choose **Quit Time Tracker** to clear the session.

### Movable capsule

[PR #17][p17] added dragging to the [fixed timer][flat]. These staged views show the same
paused timer at the top right and then the lower left. [Source at `547a14d`][s17]

![The paused timer reads 01:04:12.079 in both the top-right and lower-left positions][dragging]

- **Display** — A glass capsule without a window shadow shows `HH:MM:SS.mmm` beside one button.
- **Position** — The timer opens at the top right. Drag the time without taking focus from the
  app underneath. The panel floats above ordinary windows and keeps its position across Spaces.
- **Tracking** — Start, stop and resume with one button. Moving the panel leaves the session
  intact. Quitting clears it.

### No window shadow

[PR #14][p14] removed the window shadow from the [original capsule][fixed].
[Source at `5ffeba7`][s14]

![Glass capsule with a dark rim and a millisecond display beside Start, Stop or Resume][shadow-free]

- **Display** — The glass capsule shows `HH:MM:SS.mmm` beside a single button. The glass can
  still have a dark edge without a window shadow.
- **Position** — The timer stays fixed at the top right, above ordinary windows across Spaces.
- **Tracking** — One button starts, stops and resumes a session. Quitting clears it.

The two versions look nearly identical here. Capturing only the test windows can omit shadows.
Rows 01 and 02 of the [glass comparison][glass] show both settings. Rows 03–07 were experiments.

### Floating capsule

[PR #6][p6] turned the [requirements][plan] into a working app. Running `./run.sh` built and
launched the timer. [Source at `b89bd2a`][s6]

![Original capsule showing milliseconds with Start, Stop and Resume in turn][floating]

- **Display** — A 304 × 45 pt Liquid Glass capsule with a window shadow shows elapsed time
  down to milliseconds beside one button.
- **Position** — The timer stays fixed at the top right, above ordinary windows across Spaces.
- **Tracking** — **Start** begins a session, **Stop** pauses it and **Resume** continues it.
  Control-click the time and choose **Quit Time Tracker** to clear the session.

### Requirements

[Issue #4][i4] called for a timer that would stay visible as you switched apps and desktops.
The [design at `be7548a`][s0] specified a top-right overlay showing milliseconds and a single
button to start, stop and resume. There was no app to run yet.

[plan]: #requirements
[fixed]: #floating-capsule
[flat]: #no-window-shadow
[move]: #movable-capsule
[stack]: #stacked-timer
[shared]: #shared-timer
[bar]: #menu-bar-icon
[compact]: #compact-timer
[dual]: #session-and-total
[watch]: #stopwatch
[sync]: #synchronized-readings
[breaks]: #break-timer
[dark]: #dark-glass
[choice]: #break-or-pause
[clock]: #local-time
[install]: #local-installation
[icon]: #app-icon
[tasks]: #task-switching
[menu]: #task-menu-contrast
[edges]: #dragging-at-screen-edges
[always]: #local-time-in-every-state
[rings]: #rings-and-beam-in-the-menu-bar
[empty]: #create-task-in-the-empty-menu
[first]: #create-task-on-the-timer
[steady]: #keep-the-timer-visible-after-naming-a-task
[list]: #control-tasks-without-closing-the-list
[tint]: #steady-glass-while-naming-a-task
[picker]: #choose-a-break-duration
[progress]: #elapsed-and-allotted-break-time
[glass82]: #lighter-glass-in-the-task-menu
[cup100]: #steaming-cup-during-breaks
[slide127]: #sliding-break-cup
[optional138]: #optional-breaks
[dock139]: #dock-and-main-window
[scroll141]: #scrolling-calendar
[glass126]: #graphite-calendar
[zoom142]: #timeline-zoom
[timeline150]: #work-sessions-on-the-timeline
[work151]: #work-by-month-and-year
[year170]: #paging-through-years
[clockwise181]: #clockwise
[update181]: https://github.com/verrchu/clockwise/blob/356299c20d9ef7ce107db607adba942999df466e/README.md#run-the-timer
[fresh189]: #separate-app-storage
[data189]: README.md#saved-tasks
[s189]: https://github.com/verrchu/clockwise/tree/d3dc6d51da3879fc33eee6b31e7ca03f265eaf82
[i189]: https://github.com/verrchu/clockwise/issues/189
[names121]: #long-task-names-on-the-timer
[calendar122]: #calendar-demo
[async108]: #background-saves
[grdb107]: #local-storage-with-grdb
[saved74]: #saved-tasks-and-sessions
[study]: research/volume-bubble.md#comparing-c-in-light-mode
[c127sliding]: docs/changelog/issue-127-sliding.png
[c127open]: docs/changelog/issue-127-open.png
[c138on]: docs/changelog/issue-138-breaks-on.png
[c138off]: docs/changelog/issue-138-breaks-off.png
[c139menu]: docs/changelog/issue-139-menu.png
[c139settings]: docs/changelog/issue-139-settings.png
[c141month]: docs/changelog/issue-141-month.png
[c126week]: docs/changelog/issue-126-calendar-week.png
[c126small]: docs/changelog/issue-126-calendar-small.png
[c142hour]: docs/changelog/issue-142-calendar-hour.png
[c142day]: docs/changelog/issue-142-calendar-day.png
[c150week]: docs/changelog/issue-150-timeline-week.png
[c150day]: docs/changelog/issue-150-timeline-day.png
[c151month]: docs/changelog/issue-151-overview-month.png
[c151year]: docs/changelog/issue-151-overview-year.png
[c121names]: docs/changelog/issue-121-task-names.png
[c121break]: docs/changelog/issue-121-break.png
[c122menu]: docs/changelog/issue-122-menu.png
[c122week]: docs/changelog/issue-122-calendar-week.png
[c74before]: docs/changelog/issue-74-before-quit.png
[c74after]: docs/changelog/issue-74-restored.png
[c100start]: docs/changelog/issue-100-break.png
[c100over]: docs/changelog/issue-100-overtime.png
[c82color]: docs/changelog/issue-82-menu-color.png
[c82white]: docs/changelog/issue-82-menu-white.png
[c98half]: docs/changelog/issue-98-halfway.png
[c98over]: docs/changelog/issue-98-overtime.png
[c75]: docs/changelog/issue-75-break-picker.png
[c96idle]: docs/changelog/issue-96-before-entry.png
[c96entry]: docs/changelog/issue-96-name-entry.png
[c90idle]: docs/changelog/issue-90-idle.png
[c90create]: docs/changelog/issue-90-create.png
[c73]: docs/changelog/issue-73-empty-widget.png
[c73entry]: docs/changelog/issue-73-name-entry.png
[c81]: docs/changelog/issue-81-empty-menu.png
[c72]: docs/changelog/issue-72-menu-icon.png
[c72detail]: docs/changelog/issue-72-icon-detail.png
[c84]: docs/changelog/issue-84-clock.png
[c78]: docs/changelog/issue-78-light.png
[c78color]: docs/changelog/issue-78-tasks.png
[c71]: docs/changelog/issue-71-tasks.png
[c56]: docs/changelog/issue-56-app-icon.png
[c50]: docs/changelog/issue-50-local-time.png
[c44]: docs/changelog/issue-44-break-or-pause.png
[c41]: docs/changelog/issue-41-dark-glass.png
[c36]: docs/changelog/issue-36-break-timer.png
[c33]: docs/changelog/issue-33-stopwatch.png
[c29]: docs/changelog/issue-29-session-and-total.png
[c22]: docs/changelog/issue-22-compact-timer.png
[quit]: docs/changelog/issue-23-quit-menu.png
[screens]: docs/changelog/issue-21-multiple-displays.png
[stacked]: docs/changelog/pr-18-stacked-timer.png
[dragging]: docs/changelog/pr-17-dragging.png
[shadow-free]: docs/changelog/pr-14-shadow-free.png
[floating]: docs/changelog/pr-6-floating-timer.png
[glass]: research/images/native-comparison.png
[s127]: https://github.com/verrchu/clockwise/tree/29107b8c7a9a6e23f426baa71fb4c6e03328481a
[s138]: https://github.com/verrchu/clockwise/tree/5cc9f3caaab9baeed749acfbe3a82431c3446e35
[s139]: https://github.com/verrchu/clockwise/tree/743a6b2394da9d9f53d31de624b38efa8d237147
[s141]: https://github.com/verrchu/clockwise/tree/a3f693ec32a22c94dde90ad9802beb4013e919b2
[s126]: https://github.com/verrchu/clockwise/tree/1e8fda4578c6edd976bbe80c1bf940630ca5721a
[s142]: https://github.com/verrchu/clockwise/tree/fce083da617e5d807946da1553f215ce4678703e
[s150]: https://github.com/verrchu/clockwise/tree/9a5dd6baa8bf88630daf74d31bc904e95a31a299
[s151]: https://github.com/verrchu/clockwise/tree/e1775f76f3d7a2dff8e304e2902ea949b7775015
[s170]: https://github.com/verrchu/clockwise/tree/78d59dc758e486ddccce375eca673fab5dbf1e49
[s181]: https://github.com/verrchu/clockwise/tree/356299c20d9ef7ce107db607adba942999df466e
[s121]: https://github.com/verrchu/clockwise/tree/3647d8dc308633e631149cbdc5373d6ea419108c
[s122]: https://github.com/verrchu/clockwise/tree/a698fadcc4fc2caed42016ba5b6ffcc9b54af4f4
[s108]: https://github.com/verrchu/clockwise/tree/fc95a9b501b040fb7ee7b3760f4c9adb18fdb839
[s107]: https://github.com/verrchu/clockwise/tree/08afe1f97e4723bf8fe9eb4643531b4bf4aac733
[s100]: https://github.com/verrchu/clockwise/tree/f76e706eeab83971014eb1da3ec7e432b2bdc3ff
[s74]: https://github.com/verrchu/clockwise/tree/0ee979ae7ef46e39ba7b0d5fd2fb2e251473e6ad
[s82]: https://github.com/verrchu/clockwise/tree/cec9bf790b225a719494890edf867958fdd71d6e
[s98]: https://github.com/verrchu/clockwise/tree/072fbd3b310b0b75a7ad692be30fd204f83a3e83
[s75]: https://github.com/verrchu/clockwise/tree/9ea0b590e048f052e9666e4e4b848aa4324dc8bd
[s96]: https://github.com/verrchu/clockwise/tree/397399b32134f390630002bca1c922b1e6383e8d
[s90]: https://github.com/verrchu/clockwise/tree/ac4c2c92d609ad13e1964085f130f70be7ec3c62
[s92]: https://github.com/verrchu/clockwise/tree/0ba01edca1e3fd650a5c9eaba2d9b006a4b6c09d
[s73]: https://github.com/verrchu/clockwise/tree/6c88c8d883e3f70bb18616d5c787d303594133f4
[s81]: https://github.com/verrchu/clockwise/tree/58c4d553f696f44e14fc31093247dbb8d5cc534b
[s72]: https://github.com/verrchu/clockwise/tree/9ff315fec9eeb33cd6f6d7b37d7eea8ad2d477e6
[s84]: https://github.com/verrchu/clockwise/tree/23a7044c4ec81488957d3f8544b480683cebe523
[s79]: https://github.com/verrchu/clockwise/tree/17c983e209de8c0df719d97b924d621de8d2fec1
[s78]: https://github.com/verrchu/clockwise/tree/f6dd9855eaa7727ceb02b82feeaaa9027c006291
[s71]: https://github.com/verrchu/clockwise/tree/4787a9ddfe4a9c019fb0b9a78c309d9e23ae8e1b
[s56]: https://github.com/verrchu/clockwise/tree/6d80e29a52a18798765aa7350d7bee389bb3b7bb
[s54]: https://github.com/verrchu/clockwise/tree/08932f192135b5e63e89eadb23fa64680c3dfaac
[s50]: https://github.com/verrchu/clockwise/tree/add1c7ad6bdb358fc1c56289ca846fd560306785
[s44]: https://github.com/verrchu/clockwise/tree/ecf1add06167b2d0536b3b9578dd7f5957f02524
[s41]: https://github.com/verrchu/clockwise/tree/2580ee242d79e874d76cf474ce3f2f5e1a4bc48e
[s36]: https://github.com/verrchu/clockwise/tree/d59a5deb076053277957d4c73931c62b9f1d4516
[s38]: https://github.com/verrchu/clockwise/tree/1f8df76d79637608f2fe39a11c955b056dd96491
[s33]: https://github.com/verrchu/clockwise/tree/737f7337abe41df09581f59cd931564f1a5f6705
[s29]: https://github.com/verrchu/clockwise/tree/868cd72675f8c8a612700131abff5412ad38acc7
[s22]: https://github.com/verrchu/clockwise/tree/4b0393104c1d9f3927dcb7bee99746c1a22b2268
[s23]: https://github.com/verrchu/clockwise/tree/8c24fd21811c10441465614e62f9753e5bab3f0c
[s21]: https://github.com/verrchu/clockwise/tree/94cca3c5b469df63e49c14a6a862dcf5afca8228
[s18]: https://github.com/verrchu/clockwise/tree/03432da4a99f9eaf215c1af9b13feb507ba62192
[s17]: https://github.com/verrchu/clockwise/tree/547a14d7652861c8184dac133946425047db6644
[s14]: https://github.com/verrchu/clockwise/tree/5ffeba7b1ec7ded1f85c9bf0a842cad3576804a2
[s6]: https://github.com/verrchu/clockwise/tree/b89bd2a93c47ddcbe87cf376262fe8893363a03a
[s0]: https://github.com/verrchu/clockwise/tree/be7548a79a35be08b987f9dabc0bb8f481c2c21d
[p18]: https://github.com/verrchu/clockwise/pull/18
[p17]: https://github.com/verrchu/clockwise/pull/17
[p14]: https://github.com/verrchu/clockwise/pull/14
[p6]: https://github.com/verrchu/clockwise/pull/6
[i127]: https://github.com/verrchu/clockwise/issues/127
[i138]: https://github.com/verrchu/clockwise/issues/138
[i139]: https://github.com/verrchu/clockwise/issues/139
[i141]: https://github.com/verrchu/clockwise/issues/141
[i126]: https://github.com/verrchu/clockwise/issues/126
[i142]: https://github.com/verrchu/clockwise/issues/142
[i150]: https://github.com/verrchu/clockwise/issues/150
[i151]: https://github.com/verrchu/clockwise/issues/151
[i170]: https://github.com/verrchu/clockwise/issues/170
[i181]: https://github.com/verrchu/clockwise/issues/181
[i121]: https://github.com/verrchu/clockwise/issues/121
[i122]: https://github.com/verrchu/clockwise/issues/122
[i108]: https://github.com/verrchu/clockwise/issues/108
[i107]: https://github.com/verrchu/clockwise/issues/107
[i100]: https://github.com/verrchu/clockwise/issues/100
[i74]: https://github.com/verrchu/clockwise/issues/74
[i82]: https://github.com/verrchu/clockwise/issues/82
[i98]: https://github.com/verrchu/clockwise/issues/98
[i75]: https://github.com/verrchu/clockwise/issues/75
[i96]: https://github.com/verrchu/clockwise/issues/96
[i90]: https://github.com/verrchu/clockwise/issues/90
[i92]: https://github.com/verrchu/clockwise/issues/92
[i73]: https://github.com/verrchu/clockwise/issues/73
[i81]: https://github.com/verrchu/clockwise/issues/81
[i72]: https://github.com/verrchu/clockwise/issues/72
[i84]: https://github.com/verrchu/clockwise/issues/84
[i79]: https://github.com/verrchu/clockwise/issues/79
[i78]: https://github.com/verrchu/clockwise/issues/78
[i71]: https://github.com/verrchu/clockwise/issues/71
[i56]: https://github.com/verrchu/clockwise/issues/56
[i54]: https://github.com/verrchu/clockwise/issues/54
[i50]: https://github.com/verrchu/clockwise/issues/50
[i44]: https://github.com/verrchu/clockwise/issues/44
[i41]: https://github.com/verrchu/clockwise/issues/41
[i36]: https://github.com/verrchu/clockwise/issues/36
[i38]: https://github.com/verrchu/clockwise/issues/38
[i33]: https://github.com/verrchu/clockwise/issues/33
[i29]: https://github.com/verrchu/clockwise/issues/29
[i22]: https://github.com/verrchu/clockwise/issues/22
[i23]: https://github.com/verrchu/clockwise/issues/23
[i21]: https://github.com/verrchu/clockwise/issues/21
[i4]: https://github.com/verrchu/clockwise/issues/4
