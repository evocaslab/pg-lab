# 4. Lost commits

`./pg-lab run 4`

**What you see.** Three orders are committed and the server confirms each one. Then every PostgreSQL process is killed.
After the restart, orders are missing. With `synchronous_commit = on` the same crash loses nothing.

**Why.** With `synchronous_commit = off` the server answers "committed" before the write-ahead log is on the disk. The
log follows a moment later, and a crash in between loses what was confirmed. The database stays consistent: the last
transactions are gone, as if they had never run.

**How long the moment is.** At most three times `wal_writer_delay`. The default is 200 ms, so up to 0.6 seconds. The
lab raises it to 10 seconds, so that the crash falls into it almost every time.

**The fix.** Keep the default, `on`, for everything you have promised to somebody. `off` is a fair choice for data
you can lose or build again, and it can be set for one transaction:

```sql
BEGIN;
SET LOCAL synchronous_commit = off;
-- the page-view counter, not the order
COMMIT;
```

Do not confuse it with `fsync = off`, which can leave the whole database damaged after a crash of the machine.

**What it does not show.** The lab kills processes; it does not cut the power. Whether a disk really keeps what it
confirms is another question.

**PostgreSQL docs:** [Asynchronous commit](https://www.postgresql.org/docs/18/wal-async-commit.html),
[Write-ahead log settings](https://www.postgresql.org/docs/18/runtime-config-wal.html).
