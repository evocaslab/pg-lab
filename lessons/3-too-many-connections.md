# 3. Too many connections

`./pg-lab run 3`

**What you see.** The server allows 20 connections. 40 requests arrive at once, each with a connection of its own, and
the server refuses more than half of them. The same 40 requests, at most 5 at a time, are all served.

**Why.** Every PostgreSQL connection is a process with its own memory, so their number has a limit,
`max_connections`. The default is 100; the lab sets 20. Three of them are kept for superusers
(`superuser_reserved_connections`), so that an administrator can still get in when the rest are taken.

**The fix.** Let requests wait for one of a few open connections, which is what a connection pool does. `xargs -P 5`
plays that part here. In a program use the pool of your database library; when many programs share one server, put a
pooler such as [PgBouncer](https://www.pgbouncer.org/) in front of it.

**What to watch for.** Raising `max_connections` moves the limit and costs memory. Count the pools of all your
processes together: 10 processes with a pool of 20 can ask for 200 connections.

**Look yourself.** How many connections there are now, and what they do:

```sql
SELECT state, count(*) FROM pg_stat_activity WHERE backend_type = 'client backend' GROUP BY state;
```

**PostgreSQL docs:** [Connection settings](https://www.postgresql.org/docs/18/runtime-config-connection.html).
