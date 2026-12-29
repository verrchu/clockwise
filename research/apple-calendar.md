# Can Clockwise save work sessions in Apple Calendar?

27 December 2026 · [Research #124](https://github.com/verrchu/clockwise/issues/124)

**Yes.** Clockwise could add a finished session as an event. Direct saves need your approval
in macOS. Clockwise needs no login or credentials. Calendar handles any
[accounts you already use][accounts]. An **On My Mac** calendar works without an account.

**Keep [SQLite](../docs/database.md) as the only record.** It works offline and needs no
Calendar permission. With Calendar as the database, revoking access would hide the history
from Clockwise. Deleting an event could change your totals.
The [local-only commitment](../README.md#product-commitments) also rules out automatic saves
to a destination that might sync.

## What would you approve?

- **Export a copy.** Save an iCalendar (`.ics`) file offline, then choose [File → Import][import]
  in Calendar and pick a destination. Writing the file needs no Calendar permission. The file
  and imported events are independent copies.
- **Add events directly.** With [write-only access][store], Clockwise could save an event
  to your [default calendar][default]. EventKit shows the app a single virtual calendar.
  Clockwise can’t verify where the event will go, list real calendars or read back even its
  own events. The [EventKitUI editor and chooser][wwdc] used in iOS and Mac Catalyst examples
  are unavailable to this native Mac app.
- **Choose a calendar in Clockwise or manage copies.** Both require [full access][store].
  Clockwise could list writable calendars with a [local source][local] and find, edit or
  delete saved events. This permission allows reading events across all your calendars.
  EventKit offers no read-only permission.

[iCloud and Exchange][import] store events on their servers. Saving offline can still lead to
syncing later. [Sharing or publishing][sharing] can expose titles and work hours to others.
Even an **On My Mac** calendar can be published. A file in a synced folder can leave the Mac too.

## One session, a correction and a retry

1. Work from 09:00 to 09:25, then take a five-minute break. Once SQLite saves the completed
   session, export one event titled **Work**. Omit the task name and break. Use the saved
   UTC times so changing time zones only changes how the event displays. Base totals on
   [measured elapsed seconds](../docs/database.md#how-a-session-is-saved).
2. Suppose the end should be 09:20. A future correction in Clockwise would leave a manual
   import or write-only copy untouched. Edit or delete it in Calendar. With full access,
   Clockwise could look up the event and confirm any conflicting changes before updating it.
3. If Clockwise crashes after Calendar saves the event, retrying could add it twice. Record
   the attempt locally by session ID before saving. With full access, check any saved
   [event identifier][id]. Moving an event can change its ID. When unsure, ask the person
   to check Calendar before adding another copy. For files, reuse a stable [iCalendar UID][uid]
   per session. A second import might still duplicate it.

**Open decision.** Should the local-only policy allow an explicit export to a destination
the user controls? If so, start with a manual file and a preview of the times and title.
Decide whether to offer task names at all.

## macOS build and permission checks

When someone chooses a direct save, [check authorization][access]. If the status is
`.notDetermined`, request the minimum access needed. The macOS prompt shows the matching
purpose string from [Info.plist](../Info.plist). Today the app declares neither key.

| EventKit request | Purpose string key |
| --- | --- |
| `requestWriteOnlyAccessToEvents()` | `NSCalendarsWriteOnlyAccessUsageDescription` |
| `requestFullAccessToEvents()` | `NSCalendarsFullAccessUsageDescription` |

If access is denied, restricted or revoked, skip the export and keep tracking locally.
Report missing destinations and save failures separately. You can review access in
[System Settings → Privacy & Security → Calendars][settings].

The [current build](../build.sh) uses ad hoc signing without App Sandbox or Hardened Runtime.
[Rebuilding can trigger another prompt][signing]. A sandboxed or [hardened][runtime] app using
EventKit needs the [Calendars entitlement][entitlement] in its signature
(`com.apple.security.personal-information.calendars`). User approval is still required.

Checked the macOS 27.3 SDK headers and type-checked the EventKit APIs for the app’s
[macOS 26 target](../Package.swift). No calendar data or permission prompts were involved.

[accounts]: https://support.apple.com/guide/calendar/add-calendars-and-calendar-accounts-icl4308d6701/mac
[import]: https://support.apple.com/guide/calendar/icl1023/mac
[sharing]: https://support.apple.com/guide/calendar/share-calendars-icl32362/mac
[settings]: https://support.apple.com/guide/mac-help/mh43710/mac
[store]: https://developer.apple.com/documentation/eventkit/accessing-the-event-store
[default]: https://developer.apple.com/documentation/eventkit/ekeventstore/defaultcalendarfornewevents
[wwdc]: https://developer.apple.com/videos/play/wwdc2023/10052/
[local]: https://developer.apple.com/documentation/eventkit/eksourcetype/local
[id]: https://developer.apple.com/documentation/eventkit/ekevent/eventidentifier
[uid]: https://www.rfc-editor.org/rfc/rfc5545.html#section-3.8.4.7
[access]: https://developer.apple.com/documentation/technotes/tn3152-migrating-to-the-latest-calendar-access-levels
[signing]: https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements
[runtime]: https://developer.apple.com/documentation/xcode/configuring-the-hardened-runtime
[entitlement]: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.personal-information.calendars
