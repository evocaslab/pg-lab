# 8. Waiting migration

`./pg-lab run 8`

**What you see.** A long report has read a table and is still open. Other readers are not disturbed. Then a migration
wants to add a column. It waits for the report, and from that moment a plain `SELECT` waits too, until its own timeout
ends it. With `lock_timeout` the migration gives up after 3 seconds and the readers go on.

**Why.** `ALTER TABLE` needs an `ACCESS EXCLUSIVE` lock, which conflicts with every other lock, that of a `SELECT`
included. A transaction keeps its locks until it ends, so the report holds the migration up. Locks are given out in a
queue: the new reader would get along with the report, but it stands behind the migration. Adding a column takes
milliseconds; the outage lasts as long as the oldest open transaction.

**The fix.** One statement before the migration:

```sql
SET lock_timeout = '3s';
```

Readers now wait 3 seconds at most. The migration fails when it does not get the lock, so run it again, a few times
with a pause between. If it never gets through, look for the open transaction with the query of
[lesson 1](1-table-bloat.md).

**What it does not fix.** `lock_timeout` limits the wait, not the work. A change that rewrites or checks the whole
table keeps its lock all that time. The page of `ALTER TABLE` says which ones do, and how `NOT VALID` splits some of
them in two.

**Look yourself.** Who waits, and for whom, on any server:

```sql
SELECT pid, pg_blocking_pids(pid) AS waits_for, left(query, 60) AS query
FROM pg_stat_activity
WHERE cardinality(pg_blocking_pids(pid)) > 0;
```

**PostgreSQL docs:** [Explicit locking](https://www.postgresql.org/docs/18/explicit-locking.html),
[ALTER TABLE](https://www.postgresql.org/docs/18/sql-altertable.html),
[lock_timeout](https://www.postgresql.org/docs/18/runtime-config-client.html#GUC-LOCK-TIMEOUT),
[pg_blocking_pids](https://www.postgresql.org/docs/18/functions-info.html), which mentions the wait queue.
