# pg-lab

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="brand/generated/banner-dark.svg">
  <img alt="pg-lab" src="brand/generated/banner.svg" width="479">
</picture>

Six PostgreSQL failures you can watch on your own machine, each with its fix. For developers who use PostgreSQL and
have not met these failures yet, or have met them only in production.

Status: experimental. License: [MIT](LICENSE).

## Quick start

You need Docker and bash, on Linux or macOS. In a clone of this repository:

```bash
./pg-lab run 2
```

```text
Starting a throwaway PostgreSQL (lab 65b3722a) ...

== 2. The last seat, sold twice ==
PROBLEM: one seat, two buyers who check first and write later: 2 booked, -1 free
FIX: the check is part of the UPDATE: 1 booked, 0 free
```

The first run downloads the PostgreSQL image (about 450 MB on disk). After that a lesson takes 10 to 40 seconds.

## The lessons

| Run              | You see                                                   | The fix                                    | Read                                              |
| ---------------- | --------------------------------------------------------- | ------------------------------------------ | ------------------------------------------------- |
| `./pg-lab run 1` | A table grows to four times its size, `VACUUM` is no help | End the old transaction, then `VACUUM`     | [Table bloat](lessons/1-table-bloat.md)           |
| `./pg-lab run 2` | Two buyers get the last seat                              | Check and write in one statement           | [The last seat](lessons/2-last-seat.md)           |
| `./pg-lab run 3` | The server refuses more than half of 40 requests          | Share a few connections                    | [Connections](lessons/3-too-many-connections.md)  |
| `./pg-lab run 4` | Confirmed orders are gone after a crash                   | `synchronous_commit = on`                  | [Lost commits](lessons/4-lost-commits.md)         |
| `./pg-lab run 5` | A saved note is missing on the next page                  | Read from the primary, or wait             | [Stale replica](lessons/5-stale-replica.md)       |
| `./pg-lab run 6` | A page does ten times the work as its table grows         | An index in the query's order, and a limit | [The slower page](lessons/6-slower-every-week.md) |

`./pg-lab run all` runs them one after another. Each page explains why it happens and links to the PostgreSQL docs.

A lesson checks what it claims. It exits with code 1 when the failure does not appear or the fix does not work.

To look around afterwards, keep the database: `./pg-lab run 5 --keep` prints the commands for a `psql` session and for
removing it.

## In plain words

You learn what a fire extinguisher does by putting out a small fire in a safe place, not by reading its label. Each
lesson lights one small fire in a database nobody needs, shows you the smoke, and puts it out.

Where the picture breaks: the failures are made likely on purpose (a slow replica, a low connection limit, a delayed
log). In production the same thing happens rarely and without a label. Each page says what was changed.

## What it does to your machine

- Each lesson starts one PostgreSQL container, lesson 5 two. Each may use at most 384 MB of memory, one CPU and 250
  processes.
- The database accepts connections without a password. No port is published, and its network has no way out to the
  internet. Containers and users with access to your Docker can still reach it: put nothing of value in it.
- At the end, also after an error or Ctrl-C, the containers with their data and the network of that run are removed.
  They are found by a label with the run's id; nothing else is touched. The image stays. After a `kill -9` or a reboot,
  `docker ps -a --filter label=pg-lab.run` shows what is left; the id in the name goes to `./pg-lab down <id>`.

## Use with AI agents

This repository ships an [Agent Skills](https://agentskills.io) definition at
[skills/pg-lab/SKILL.md](skills/pg-lab/SKILL.md) so coding agents (Claude Code, Codex, Gemini CLI, and others) can run
lessons, inspect kept labs, and clean them up.

Copy or symlink `skills/pg-lab` into your agent's skills directory (for example `~/.claude/skills/pg-lab` or
`~/.agents/skills/pg-lab`), or open a clone of this repository and ask your agent to read `skills/pg-lab/SKILL.md`.

Example requests:

- "Run lesson 2 with `--keep`, query `flight` and `booking` to show the result, and tear the lab down when done."
- "Use `pg-lab` to demonstrate stale replica reads and explain the two fixes."

The agent needs Docker access to run lessons. Every lab runs on an `--internal` network with no published ports, and
kept labs should be removed with `./pg-lab down <id>` when finished.

## Something else may suit you better

We read these pages in December 2026 and did not run the labs.

- [SadServers](https://sadservers.com/labs/postgres/): broken servers on live virtual machines, for you to repair:
  connection failures, locks, a full disk. Better for practising how to find a cause. pg-lab shows you the cause.
- [postgresql-incident-labs](https://github.com/dba-iguler/postgresql-incident-labs): replication lag, WAL growth,
  Patroni failover and etcd. Better if you run PostgreSQL clusters. pg-lab has no failover lesson.
- [postgres-labs](https://github.com/endofcake/postgres-labs): introductory labs with Docker Compose, last changed in 2017.
- The [PostgreSQL documentation](https://www.postgresql.org/docs/18/index.html) is the authority on all of this.
  pg-lab covers six of its topics and is no course in administration, tuning or backups.

[WHY.md](WHY.md) compares more of them and says why pg-lab exists.

## Help and changes

[CONTRIBUTING.md](CONTRIBUTING.md) says how to report a problem, run the tests and add a lesson,
[SECURITY.md](SECURITY.md) how to report a vulnerability, and [CHANGELOG.md](CHANGELOG.md) what changed.

## How this is built

Most of this code and documentation is written by AI coding agents (Claude Code and others) under the maintainer's
direction. The CI workflow runs the linters, the tests and all six lessons on every change. Not every line is reviewed
by a person. The working rules are in [AGENTS.md](AGENTS.md), the system layout in [ARCHITECTURE.md](ARCHITECTURE.md),
the supported workflows in [docs/user-stories.md](docs/user-stories.md), and the name and mark in [BRAND.md](BRAND.md).
