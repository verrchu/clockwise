# Stopwatch database

Stopwatch keeps its [local data](../README.md#saved-tasks) in two SQLite tables. A task may
have no sessions yet. Every work period and every break belongs to exactly one task.

```mermaid
---
title: SQLite header · PRAGMA user_version = 1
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
```

**PK** marks a primary key, **FK** a foreign key and **UK** a unique field. Stopwatch uses
two values in the SQLite file header. `PRAGMA application_id` identifies Stopwatch (`0x53545743`).
`PRAGMA user_version` holds the last applied migration number, currently **1**.

## How a session is saved

The [initial schema](../Sources/Stopwatch/Migrations/v001.sql) uses strict tables. SQLite assigns
IDs on insert. The task list follows `creation_order`. The app checks names for duplicates
without regard to case, including non-ASCII names. Each task’s total sums `elapsed_seconds`
from its work rows. The last work row by ID supplies the task and Session on launch.

The unique partial index `one_open_session` allows at most one row with a null `ended_at`.
Starting a break closes the work row and inserts a break for the same task. Only a break has
`planned_seconds`, in five-minute steps from 300 to 3600. Switching tasks closes the old row and
opens the new one at the same instant in one transaction. Pause and normal quit close the row.

Timestamps are Unix seconds in UTC. The Mac’s current time zone controls display. Stopwatch
measures durations with `ContinuousClock` so clock changes cannot add or subtract work.
Each tick updates the current row’s `last_saved_at` and whole elapsed seconds. A normal stop
rounds the entire interval to the nearest second, with half a second rounding up.

For example, after a crash at 09:03 the last save might show 180 seconds of work. On reopening
at 10:00, Stopwatch sets `ended_at` to that row’s `last_saved_at` and keeps the 180 seconds.
The next Play inserts a fresh row. Reopening again leaves the closed row unchanged.

## Add a migration

1. Add the next numbered UTF-8 SQL file under [Migrations](../Sources/Stopwatch/Migrations/),
   such as `v002.sql`. Keep released migrations unchanged. Leave transaction control and
   `user_version` to the migration runner.
2. Append `String(decoding: PackageResources.v002_sql, as: UTF8.self)` to
   [`Migrations.scripts`](../Sources/Stopwatch/SessionStore.swift). The first entry is version 1.
   Swift Package Manager embeds the SQL in the executable via [`Package.swift`](../Package.swift).
   Installed copies need no checkout or separate migration files.
3. Update this diagram, the queries and the [schema tests](../Tests/StopwatchTests/StorageTests.swift).
   Verify fresh creation, an upgrade preserving saved sessions, a second launch and rollback
   on failure with `swift test`. Use disposable data to check the packaged app away from the
   source tree.

On open, Stopwatch locks its data directory and checks the file identity and version. It applies
pending scripts in order, updating the header after each one. The scripts, version updates,
validation and recovery all commit together. Failure rolls back the transaction.

On first launch, Stopwatch builds the database in a temporary directory alongside its destination.
Only after validation and commit does it move the file into place in one atomic operation. If
another file has appeared there, it stays intact. A failed first migration can be retried on
the next launch. An existing empty, unknown or newer database stops launch without replacement.

Stopwatch rejects symbolic links and files with multiple hard links before recovery. This keeps
another directory from providing a second path to a live session. Before writing, the running
copy checks that its path still points to the original file.
