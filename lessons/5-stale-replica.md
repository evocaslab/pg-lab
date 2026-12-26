# 5. Stale replica

`./pg-lab run 5`

**What you see.** A note is saved on the primary. A read from the replica right after it finds no note. A read from the
primary finds it, and so does a read from the replica that waits until the note has arrived.

**Why.** Streaming replication is asynchronous by default: the primary confirms a commit without waiting for the
replica. The gap is usually small. It grows under load, and here it is 5 seconds on purpose
(`recovery_min_apply_delay`).

**The fix, two ways.**

- Read from the primary whatever a user has just written, and from the replica what may be a little old.
- Or remember the log position of the write, `pg_current_wal_lsn()` on the primary, and read from the replica once
  `pg_last_wal_replay_lsn()` has reached it. Set a time limit, and go to the primary when it runs out.

**What does not help alone.** `synchronous_commit = on` with a synchronous replica waits until the replica has stored
the log, not until its queries can see the change. `remote_apply` waits for that, and every such commit then takes as
long as the replica needs.

**Look yourself.** `./pg-lab run 5 --keep`, then `./pg-lab psql <id> replica` with the id it prints. This shows the time
since the last change the replica applied; it also grows when nobody writes anything:

```sql
SELECT now() - pg_last_xact_replay_timestamp() AS last_change_was;
```

**PostgreSQL docs:** [Hot standby](https://www.postgresql.org/docs/18/hot-standby.html),
[Replication settings](https://www.postgresql.org/docs/18/runtime-config-replication.html),
[Recovery information functions](https://www.postgresql.org/docs/18/functions-admin.html).
