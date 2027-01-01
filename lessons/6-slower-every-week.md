# 6. The page that gets slower every week

`./pg-lab run 6`

**What you see.** A page lists the orders of one customer. With 10,000 orders in the table it touches 149 blocks of 8 kB
to show 10 rows. With 200,000 it touches 2,903 to show 200. Nobody changed the code. With an index and a limit the page
touches 23 blocks, and still 23 when the table has doubled again.

**Why.** Two things are missing, and each grows by itself:

- **No index.** PostgreSQL reads the whole table to find the rows of one customer. Twice the table, twice the work.
- **No limit.** A loyal customer has more orders each week, and the page shows them all.

On a developer's machine the table is small, so the page looks fast. That is why the lesson counts blocks and rows, not
milliseconds: the count shows the growth on any machine.

**How to find it.** `pg_stat_statements` adds up what each statement cost, with the values replaced by `$1`. In the
lesson 200 quick lookups and 20 visits of the page come in, and the page stands first by total time. Then `EXPLAIN` says
how the statement runs: `Seq Scan on purchase` means that it reads the whole table.

**The fix.** An index in the order of the query, then a limit:

```sql
CREATE INDEX purchase_page ON purchase (customer_id, placed_at DESC, id DESC);

SELECT id, placed_at, total FROM purchase
WHERE customer_id = 7
ORDER BY placed_at DESC, id DESC
LIMIT 20;
```

The customer comes first in the index, then the order of the list. So PostgreSQL goes to the newest order of this
customer, takes 20 and stops, with nothing to sort. The index alone is not enough: the lesson shows that the page then
still returns every order, 210 blocks for 200 rows.

**What it costs.** Every `INSERT` now writes to one more index. On a table in use, build it with
`CREATE INDEX CONCURRENTLY`: a plain `CREATE INDEX` makes writers wait until it is done.

**The next page.** `OFFSET 10000` still reads the 10,000 rows it skips. Ask for what comes after the last row shown:

```sql
SELECT id, placed_at, total FROM purchase
WHERE customer_id = 7 AND (placed_at, id) < ('2026-09-25 21:27+00', 380007)
ORDER BY placed_at DESC, id DESC
LIMIT 20;
```

**Made likely on purpose.** The table grows by weeks in a second, and the orders are spread evenly over 1,000 customers.
`pg_stat_statements` has to be loaded when the server starts; `pg-lab` does that with
`shared_preload_libraries=pg_stat_statements`. Many hosted servers have it on already.

**Look yourself.** `./pg-lab run 6 --keep`, then open `psql` with the printed command. The index is there now. See what
the page does with it, then without it:

```sql
EXPLAIN (ANALYZE, BUFFERS) SELECT id, placed_at, total FROM purchase
WHERE customer_id = 7 ORDER BY placed_at DESC, id DESC LIMIT 20;
DROP INDEX purchase_page;
```

Run the first statement again: `Index Scan` has become `Seq Scan` (or `Parallel Seq Scan`, when PostgreSQL shares the
reading between processes), and `Buffers` went from 23 to several thousand. The limit alone does not help: to find the
newest 20, the whole table is read.

This asks any server with the extension which statements cost it the most. The lesson cleared the numbers at its end, so
the list here is short:

```sql
SELECT calls, round(total_exec_time) AS total_ms, rows / calls AS rows_per_call,
       (shared_blks_hit + shared_blks_read) / calls AS blocks_per_call, left(query, 60) AS query
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT 10;
```

**PostgreSQL docs:** [pg_stat_statements](https://www.postgresql.org/docs/18/pgstatstatements.html),
[Using EXPLAIN](https://www.postgresql.org/docs/18/using-explain.html),
[Indexes and ORDER BY](https://www.postgresql.org/docs/18/indexes-ordering.html),
[LIMIT and OFFSET](https://www.postgresql.org/docs/18/queries-limit.html),
[CREATE INDEX](https://www.postgresql.org/docs/18/sql-createindex.html).
