# 2. The last seat, sold twice

`./pg-lab run 2`

**What you see.** One seat is free. Two buyers ask at the same moment, and both get it: 2 booked, -1 free. With the
check inside the `UPDATE`, one of them gets it and the other does not.

**Why.** Each buyer runs `SELECT free` and then `UPDATE`. Both read 1 before either of them writes. A transaction
around the two statements does not help at the default isolation level, Read Committed: the `SELECT` takes no lock, so
nothing makes the second buyer wait.

**The fix.** One statement that checks and writes:

```sql
UPDATE flight SET free = free - 1 WHERE free > 0 RETURNING 1;
```

The second buyer waits for the row lock. When the first one commits, PostgreSQL checks `free > 0` again on the new
version of the row, and no row matches. No row returned means "sold out".

**Other ways.** `SELECT ... FOR UPDATE` when the program must think between the read and the write. The Serializable
level, when several rows are involved; the program must then be ready to retry. A `CHECK (free >= 0)` constraint is a
good last guard next to any of them: here it would have turned the second sale into an error.

**Look yourself.** `./pg-lab run 2 --keep`, then open two `psql` sessions with the printed command. The run left the
seat taken (`free` is 0), so set it free again in one session before starting the two transactions:

```sql
UPDATE flight SET free = 1;
```

Now run this in the first session:

```sql
BEGIN;
UPDATE flight SET free = free - 1 WHERE free > 0 RETURNING 1;
```

It returns `1` (`UPDATE 1`) and holds the row lock while the transaction stays open. Run the same two statements in the
second session: it waits until the first transaction ends. Run `COMMIT;` in the first session and the second one
finishes right away with no row returned (`UPDATE 0`); run `ROLLBACK;` instead and the second session gets the seat
(`1`, `UPDATE 1`).

**PostgreSQL docs:** [Transaction isolation](https://www.postgresql.org/docs/18/transaction-iso.html),
[Explicit locking](https://www.postgresql.org/docs/18/explicit-locking.html),
[UPDATE](https://www.postgresql.org/docs/18/sql-update.html).
