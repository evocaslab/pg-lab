# 7. Stale statement

`./pg-lab run 7`

**What you see.** A program reads an account with a prepared `SELECT *`. A migration adds a column. The next read of
the same program fails: `cached plan must not change result type`. With the columns written out, the same migration
goes unnoticed.

**Why.** A prepared statement belongs to a connection and lives as long as it does. After a change of the table,
PostgreSQL plans the statement again. `SELECT *` now has one column more, and the server refuses to return another
shape of row than the one it promised when the statement was prepared.

You may prepare statements without knowing it: many database libraries do so for queries that repeat. A new program
starts clean, so the error meets only the old one that still runs during a deployment, and not the tests.

**The fix.** Name the columns you read. It holds for a column that is added. Dropping a column the query names, or
changing its type, breaks the running program all the same: first release a version that no longer needs the old
column, then change the table.

**If it happens now.** Close the old connections, by a restart of the program or of its pool. `DEALLOCATE ALL` clears
one connection. Inside a transaction the error also ends the transaction, so a retry must start it anew.

**PostgreSQL docs:** [PREPARE](https://www.postgresql.org/docs/18/sql-prepare.html) describes how long a statement lives
and when it is planned again, [ALTER TABLE](https://www.postgresql.org/docs/18/sql-altertable.html) the migration. We
did not find the error itself described on these pages; the lesson shows it.
