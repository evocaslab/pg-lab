# Why pg-lab

Many developers use PostgreSQL for years before they meet table bloat, two buyers for one seat, too many connections,
commits lost in a crash or a stale read from a replica. Reading about a failure does not show how it looks in a running
database, or prove that the fix works. `pg-lab` makes each of five failures happen in throwaway Docker containers on
your machine, applies the fix, and exits with code 1 when either one does not behave as claimed.

## When not to use it

- You want to practise finding the cause of a failure you do not know. `pg-lab` tells you the cause.
- You want a course in administration, tuning, backups or failover.
- You cannot run Docker, or want something that needs no install.

## Compared with

Checked on 2026-12-31.

| Alternative                                                                        | Best at                                                                                                                                         | Pick it instead when                                              |
| ---------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| [SadServers](https://sadservers.com/labs/postgres/)                                | PostgreSQL troubleshooting scenarios on live Linux virtual machines                                                                             | You want to practise finding and repairing a fault yourself       |
| [DBHelm](https://dbhelm.com/learn)                                                 | A PostgreSQL 18 course in the browser, from basic SQL to VACUUM, WAL and replication, with incident scenarios                                   | You want guided lessons without installing anything               |
| [Crunchy Data tutorials](https://www.crunchydata.com/developers/tutorials)         | Exercises against a Postgres database running in the browser                                                                                    | You want to learn SQL, schema design or extensions                |
| [incident-lab](https://github.com/motokazmin/incident-lab)                         | Production incidents of a Go service with PostgreSQL and other parts, in microVMs under load; needs Linux with KVM, its interface is in Russian | You want to debug a whole running service                         |
| [postgresql-incident-labs](https://github.com/dba-iguler/postgresql-incident-labs) | Scenarios such as replication lag, WAL growth and Patroni failover                                                                              | You run PostgreSQL clusters; `pg-lab` has no failover lesson      |
| [postgres-labs](https://github.com/endofcake/postgres-labs)                        | Introductory labs with Docker Compose, last changed in 2017                                                                                     | You are new to PostgreSQL and want to start with setup and `psql` |
| [postgres-howtos](https://github.com/postgres-ai/postgres-howtos)                  | A collection of written how-to articles                                                                                                         | You know the problem and want to read how to handle it            |

What `pg-lab` is for: one command shows the failure and the fix, and checks both, on your own machine. An
[Agent Skills](https://agentskills.io) file lets a coding agent run a lesson for you.

## What stays out

Five self-contained failures, their fixes and the removal of their containers and networks. Cluster failover, SQL
training, tuning and restore drills belong to other tools.

## Sources

Opened on 2026-12-31: [SadServers](https://sadservers.com/) and its
[PostgreSQL labs](https://sadservers.com/labs/postgres/), [DBHelm](https://dbhelm.com/learn),
[Crunchy Data tutorials](https://www.crunchydata.com/developers/tutorials), and the READMEs of
[incident-lab](https://github.com/motokazmin/incident-lab),
[postgresql-incident-labs](https://github.com/dba-iguler/postgresql-incident-labs),
[postgres-labs](https://github.com/endofcake/postgres-labs) and
[postgres-howtos](https://github.com/postgres-ai/postgres-howtos). None of the labs was run. Other tools may exist.
