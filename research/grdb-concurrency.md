# Asynchronous database access in Stopwatch

26 December 2026 · [GRDB migration][adoption] · [Async follow-up][issue]

**Outcome.** The [initial GRDB release][adoption] used synchronous calls. Stopwatch now uses
async `read` and `write` on a single `DatabaseQueue` and one consumer of timer events. See
[background saves](../docs/database.md#background-saves) for the implementation.

## What GRDB provides

[GRDB 7.12.1][concurrency] provides synchronous and asynchronous overloads with the same names.
A synchronous call makes its caller wait, even when GRDB executes SQL on its own queue.
In an async function, `try await queue.write { db in … }` suspends the caller. GRDB runs the
closure on its writer queue and [commits the transaction or rolls it back][writer].
Keep the SQL inside the closure synchronous. Return values that can cross isolation boundaries,
never the live connection or a cursor. GRDB’s [SwiftUI example][demo] demonstrates an async
write that groups multiple changes.

- Start with one queue. A `DatabasePool` can overlap reads with writes if calendar queries
  eventually justify it. Both choices serialize writes. Pooling alone won’t unblock the UI.
- GRDB also offers callbacks and Combine publishers. Swift concurrency fits our existing timer
  tasks and lets one consumer await a write and handle its error before moving on.
- [Opening the connection][init] still involves synchronous work. Keep file checks, locking,
  opening, validation, recovery and closing off the main actor too. A dedicated serial dispatch
  queue can handle synchronous setup. [DatabaseMigrator.asyncMigrate][migrator] also provides
  a completion handler. Present the initial state only after recovery succeeds.

## What Stopwatch has to order

Imagine a save at second 5 for Writing stalls. At second 8 the user starts Reading and at
second 11 quits. Writing must finish at 8 seconds and Reading at 3. Timing based on database
completion would charge storage delays to the user.

1. Capture input order, a monotonic instant and a UTC timestamp on the main actor. Use one
   ordered stream of immutable commands and one consumer. A separate task per click or tick
   can reach the database out of order. An [actor alone][actors] gives no FIFO guarantee.
2. Keep the display clock independent of disk latency. Save every second when storage keeps up.
   During a stall, replace only a waiting tick for the same session with a newer tick. Preserve
   every transition. Apply backpressure to new actions before accepting more than can be saved.
3. Publish each accepted action immediately on the main actor. Save a switch in one
   transaction. Match a checkpoint to the expected open session ID and check the row count.
   A stale checkpoint must never change a newer session. A save completion must never replace
   the live reading.
4. On error, pause the consumer. Retry the original command with its captured time. A timer
   task can be cancelled when switching tasks, so keep the persistence consumer independent.
   GRDB supports cancellation of async work, including rolling back interrupted writes.
5. For [Quit][quit], stop accepting actions and capture the final time once. Show the paused
   work readings with the same rounding used for storage. Return `.terminateLater`, drain
   earlier commands, save the final state and [reply to AppKit][reply] exactly once on the
   main actor. Keep Retry and Quit Without Saving available on failure.

## Local check

Using the [pre-GRDB timer][baseline] with a disposable database, we deliberately slowed one
checkpoint with a SQL trigger. It took 91–106 ms over five runs. A main-actor task scheduled
every 25 ms ran before and after each checkpoint, and never during it. The trigger simulates
a stall. These times do not describe normal saves.

We ran a separate Swift program five times with GRDB 7.12.1, the initial SQL schema and a
disposable database. It applied migrations with `asyncMigrate` and used one consumer for three
commands. The first async write waited at a gate after updating the open row. The main actor
handled eight callbacks spaced 25 ms apart while the gate was closed. It enqueued a switch on
the second callback and a quit command on the fifth. We then released the gate.

Every run committed the checkpoint, switch and final save in that order. Reopening showed
Writing at 8 seconds and Reading at 3 with both rows closed. Cancelling a separate transaction
while it was held rolled back the inserted task. This checks ordering and responsiveness under
an artificial stall. It does not measure typical disk latency or exercise AppKit’s Quit menu.

## App verification

The [Stopwatch tests](../Tests/StopwatchTests/AsyncStorageTests.swift) use a GRDB
`TransactionObserver` to hold the first session update open in a disposable database.
While that write was pending, the main actor advanced the live readings, switched tasks
and handled two Quit requests. A trigger recorded one closing update per interval. Reopening
showed 8 seconds for Writing and 3 for Reading, both with and without a timed break in
between. Cancelling a separate switch inside SQLite left the original row open and allowed
a retry. Other checks cover slow opening, pending changes, retries and discarding changes.

For a desktop check, repeat the delayed write through the menu and widget. Check the recorded
times after relaunch. Verify that every display and the menu agree.

[baseline]: https://github.com/verrchu/clockwise/tree/0d61551cda0e40ddf0eaa2b3554934d91c296423
[issue]: https://github.com/verrchu/clockwise/issues/108
[adoption]: https://github.com/verrchu/clockwise/issues/107
[concurrency]: https://github.com/groue/GRDB.swift/blob/v7.12.1/GRDB/Documentation.docc/Concurrency.md
[writer]: https://github.com/groue/GRDB.swift/blob/v7.12.1/GRDB/Core/DatabaseWriter.swift#L630-L654
[init]: https://github.com/groue/GRDB.swift/blob/v7.12.1/GRDB/Core/SerializedDatabase.swift#L49-L69
[migrator]: https://github.com/groue/GRDB.swift/blob/v7.12.1/GRDB/Migration/DatabaseMigrator.swift#L376-L398
[demo]: https://github.com/groue/GRDB.swift/blob/v7.12.1/Documentation/DemoApps/GRDBDemo/GRDBDemo/Database/AppDatabase.swift#L131-L156
[actors]: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0306-actors.md
[quit]: https://developer.apple.com/documentation/appkit/nsapplication/terminatereply/terminatelater
[reply]: https://developer.apple.com/documentation/appkit/nsapplication/reply(toapplicationshouldterminate:)
