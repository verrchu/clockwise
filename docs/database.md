# Clockwise database

The app stores [local data](../README.md#saved-tasks) in `tracking.sqlite`. Each task can
have any number of sessions. Every work period and every break belongs to exactly one task.
GRDB maintains an independent table of completed migrations.

```mermaid
---
title: Clockwise · tracking.sqlite
---
erDiagram
    direction LR
    tasks ||--o{ sessions : owns
    tasks {
        INTEGER id PK
        TEXT name UK
        INTEGER creation_order UK
    }
    sessions {
        INTEGER id PK
        INTEGER task_id FK
        TEXT kind "work or break"
        REAL started_at "UTC"
        REAL ended_at "NULL while active"
        REAL last_saved_at "UTC"
        INTEGER elapsed_seconds
        INTEGER planned_seconds "Break only"
    }
    grdb_migrations {
        TEXT identifier PK "v001"
    }
```

**PK** marks a primary key, **FK** a foreign key and **UK** a unique field. The SQLite header’s
`application_id` identifies the app (`0x53545743`). GRDB’s [DatabaseMigrator][migrator] records
each applied migration in `grdb_migrations`. The first identifier is `v001`.

The current bundle identifier is `com.github.verrchu.clockwise`. Its first launch creates
a fresh database in its own [Application Support folder](../README.md#saved-tasks). The
app leaves databases from earlier app identities alone. See the [app history][earlier]
for the earlier transition to GRDB.

[migrator]: https://github.com/groue/GRDB.swift/blob/v7.12.1/GRDB/Migration/DatabaseMigrator.swift
[earlier]: ../CHANGELOG.md#local-storage-with-grdb

## How a session is saved

The [initial schema](../Sources/Clockwise/Migrations/v001.sql) uses strict tables. SQLite assigns
IDs on insert. The task list follows `creation_order`. The app checks names for duplicates
without regard to case, including non-ASCII names. Each task’s total sums `elapsed_seconds`
from its work rows. The last work row by ID supplies the task and Session on launch.

The unique partial index `one_open_session` allows at most one row with a null `ended_at`.
Starting a break closes the work row and inserts a break for the same task. Only a break has
`planned_seconds`, in five-minute steps from 300 to 3600. Switching tasks closes the old row and
opens the new one at the same instant in one transaction. Pause and normal quit close the row.

Timestamps are Unix seconds in UTC. The Mac’s current time zone controls display. The app
measures durations with `ContinuousClock` so clock changes cannot add or subtract work.
Each tick updates the current row’s `last_saved_at` and whole elapsed seconds. A normal stop
rounds the entire interval to the nearest second, with half a second rounding up.

For example, after a crash at 09:03 the last save might show 180 seconds of work. On reopening
at 10:00, the app sets `ended_at` to that row’s `last_saved_at` and keeps the 180 seconds.
The next Play inserts a fresh row. Reopening again leaves the closed row unchanged.

## Background saves

[TimerSession](../Sources/Clockwise/TimerSession.swift) captures each action on the main actor.
The timer, task list and every display share one live reading. Storage completions never replace
it. A single consumer sends changes to [SessionStore](../Sources/Clockwise/SessionStore.swift)
in order and awaits each transaction on GRDB’s `DatabaseQueue`. Cancelling a display tick
when switching tasks leaves the writer running.

A session can start and stop before its insert commits. Each interval has an in-memory token.
After a successful insert the store pairs the token with SQLite’s row ID. A checkpoint or
stop must match that token and update exactly one open row with that ID. A failed switch
rolls back the entire transaction and leaves the previous pair intact.

Only a waiting checkpoint at the end of the queue can be replaced, and only by a newer one
for the same interval. At 32 waiting changes, task controls pause until there’s room. Clock
updates and Quit still work. Quit stops input and captures the final time once. The timer
shows the paused reading with the completed session rounded to the nearest second. During a
break it returns to the last work reading. AppKit waits asynchronously for the writer to
finish and release the database.

A failed save pauses the queue. **Retry** repeats the same event with both original times.
**Quit Without Saving** discards that event and all later changes. See the
[concurrency study](../research/grdb-concurrency.md) and
[delayed-write tests](../Tests/ClockwiseTests/AsyncStorageTests.swift).

## Reading work for the calendar

The [history source](../Sources/Clockwise/CalendarHistorySource.swift) reads the visible day
or week. Month and Year also load one neighboring page on each side for scrolling. It uses
the existing GRDB queue and reads only work rows that overlap the requested dates. The range
includes its start and excludes its end. Two sessions can meet at a boundary without overlapping.
The [local day index](../Sources/Clockwise/CalendarHistory.swift) keeps each row’s original ID
and timestamps. A session crossing midnight contributes to each day it touches. Splitting the
measured duration at the same rounded boundary on both sides preserves the recorded total.
If the wall clock moves back past the start, the measured duration determines placement.
For live work, the calendar counts back from the adjusted time to place the interval on
the current date. The stored start stays unchanged, even if it is now on a future date.

While the window is visible, the source refreshes after a committed transition, a change of
date range or time zone, or local midnight. It discards superseded reads. Hiding the window
cancels pending work and drops its subscription. Showing it again loads the latest revision.
An active row uses the timer’s monotonic start for its elapsed reading. Checkpoints never
trigger a reload. A failed read clears the history and exposes a retry action without sharing
SQLite diagnostics or task data.

## Add a migration

1. Add the next numbered UTF-8 SQL file under [Migrations](../Sources/Clockwise/Migrations/),
   such as `v002.sql`. Keep released migrations and their identifiers unchanged. GRDB manages
   each script’s transaction and migration record.
2. Register it after the last step in [`Migrations.migrator`](../Sources/Clockwise/SessionStore.swift).
   Swift Package Manager [embeds](../Package.swift) the SQL in the app. For example, adding
   `v002.sql` needs the following registration.

   ```swift
   migrator.registerMigration("v002") { db in
       try db.execute(sql: String(decoding: PackageResources.v002_sql, as: UTF8.self))
   }
   ```

3. Update the diagram, queries and [schema tests](../Tests/ClockwiseTests/StorageTests.swift).
   Verify fresh creation, an upgrade preserving saved sessions, a second launch and rollback
   on failure with `swift test`. Use disposable data to check the packaged app away from the
   source tree.

## Startup and recovery

The store uses a dedicated serial dispatch queue for file checks, opening, migration and
closing. GRDB reads and writes run asynchronously. The menu and panels appear only after
validation and recovery succeed. A Quit request during launch waits for startup and closes
the store without presenting the timer.

The app locks its data directory before opening a file. On first launch it builds the
database in a temporary directory alongside its destination. It validates the result and
closes the connection before moving the file into place in one atomic operation. If another
file appears at the destination, the original stays intact. If setup fails, launch again
after resolving the error.

For an existing file, the app checks its identity and requires a complete sequence of
known migration identifiers from the beginning. An empty file, an unknown identifier or a
gap in the sequence stops launch before migration or recovery. GRDB applies each remaining
step in order. If a step fails, GRDB rolls back that step and its identifier. Earlier
successful steps remain committed. The next launch retries from the failed step.

After migration, a single transaction checks integrity and foreign keys, validates the
saved readings and closes any interrupted interval at the last save. The app rejects
symbolic links and files with multiple hard links before recovery. Before writing, the running
copy checks that its path still points to the original file.
