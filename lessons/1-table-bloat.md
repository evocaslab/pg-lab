# 1. Table bloat

`./pg-lab run 1`

**What you see.** A table of 100,000 rows takes 3.5 MB. After three updates of every row it takes 14 MB, and `VACUUM`
removes nothing while an old report is still open. When the report ends, `VACUUM` removes the dead rows and the next
update adds nothing to the table.

**Why.** An `UPDATE` in PostgreSQL writes a new version of the row and leaves the old one in place, because a
transaction that started earlier may still need it. `VACUUM` marks old versions as free space once no transaction can
see them. One forgotten session with an open snapshot holds that up for every table it could read.

**The fix.** End the old transaction, then let `VACUUM` run. In production autovacuum does the second part; the lesson
turns it off for its table so that the moment is visible. To keep a session from staying open for ever, set
`idle_in_transaction_session_timeout`, and `transaction_timeout` where long transactions are not expected.

**What it does not fix.** The table stays at 14 MB. `VACUUM` makes the space reusable and seldom gives it back to the
disk. `VACUUM FULL` does, but it locks the table while it rewrites it.

**Look yourself.** This finds the oldest open transactions on any server:

```sql
SELECT pid, state, now() - xact_start AS open_for, left(query, 60) AS query
FROM pg_stat_activity
WHERE xact_start IS NOT NULL
ORDER BY xact_start;
```

**PostgreSQL docs:** [Routine vacuuming](https://www.postgresql.org/docs/18/routine-vacuuming.html),
[Transaction isolation](https://www.postgresql.org/docs/18/transaction-iso.html),
[pgstattuple](https://www.postgresql.org/docs/18/pgstattuple.html), which the lesson counts dead rows with.
