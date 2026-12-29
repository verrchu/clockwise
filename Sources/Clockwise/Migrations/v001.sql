PRAGMA application_id = 0x53545743; -- STWC

CREATE TABLE tasks (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE CHECK (name <> ''),
    creation_order INTEGER NOT NULL UNIQUE CHECK (creation_order >= 0)
) STRICT;

CREATE TABLE sessions (
    id INTEGER PRIMARY KEY,
    task_id INTEGER NOT NULL REFERENCES tasks(id),
    kind TEXT NOT NULL CHECK (kind IN ('work', 'break')),
    started_at REAL NOT NULL,
    ended_at REAL,
    last_saved_at REAL NOT NULL,
    elapsed_seconds INTEGER NOT NULL DEFAULT 0 CHECK (elapsed_seconds >= 0),
    planned_seconds INTEGER,
    CHECK (ended_at IS NULL OR ended_at = last_saved_at),
    CHECK ((kind = 'work' AND planned_seconds IS NULL)
        OR (kind = 'break' AND planned_seconds IS NOT NULL
            AND planned_seconds BETWEEN 300 AND 3600 AND planned_seconds % 300 = 0))
) STRICT;

CREATE INDEX task_sessions ON sessions(task_id, kind);
-- Every unfinished row has the same index key, even across tasks and breaks.
CREATE UNIQUE INDEX one_open_session ON sessions((1)) WHERE ended_at IS NULL;
