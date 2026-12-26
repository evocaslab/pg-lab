# 6. Silent backfill

`./pg-lab run 6`

**What you see.** Three invoices need a currency. The owner of the table updates all of them, and the server answers
`UPDATE 0`: no error, and nothing changed. With one setting the same statement fails loudly. With the right role it
changes all three.

**Why.** Row-level security adds the policy's condition to every query, as if it stood in the `WHERE`. Here a row is
visible when its tenant equals the setting `app.tenant`. A backfill sets no tenant, so no row matches, and an `UPDATE`
of no rows is a success. The owner of a table is normally exempt; `FORCE ROW LEVEL SECURITY` ends that. Superusers are
always exempt, which is why the same script works on a laptop where everybody is `postgres`.

**The fix, in two parts.**

- Put `SET row_security = off;` at the start of every backfill and every dump. It does not switch the policies off: a
  query that a policy would filter becomes an error.
- Run the backfill as a role with `BYPASSRLS`, kept for that job and never used by the application. Or set the tenant
  and update one tenant after the other.

And let a backfill check its own result: count the rows that are left. Count as a role that sees them all.

**PostgreSQL docs:** [Row security policies](https://www.postgresql.org/docs/18/ddl-rowsecurity.html),
[row_security](https://www.postgresql.org/docs/18/runtime-config-client.html#GUC-ROW-SECURITY),
[CREATE ROLE](https://www.postgresql.org/docs/18/sql-createrole.html) for `BYPASSRLS`.
