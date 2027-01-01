---
name: pg-lab
description: >-
  Run and inspect pg-lab PostgreSQL 18 failure-and-fix lessons in throwaway
  Docker containers. Use when demonstrating PostgreSQL failure modes (table
  bloat, race conditions, connection limits, lost commits, stale replicas,
  slow queries) or working with the pg-lab CLI.
license: MIT
compatibility: Requires bash 3.2+ and Docker on Linux or macOS.
---

# pg-lab

`pg-lab` runs six self-contained PostgreSQL 18.7 failure-and-fix lessons in throwaway Docker containers. Each lesson
provokes a real failure, verifies that it occurred (`PROBLEM:`), applies the fix, and verifies that the fix worked
(`FIX:`). If either check does not match what is expected, the lesson exits with code `1`.

Run all commands from the root of a `pg-lab` checkout.

## Commands

```bash
./pg-lab list                          # list the six lessons (does not touch Docker)
./pg-lab run <1-6>                     # run one lesson and remove its containers on exit
./pg-lab run <1-6> --keep              # run one lesson and leave containers running
./pg-lab run all                       # run all six lessons sequentially (cannot use --keep)
./pg-lab psql <run> [primary|replica]  # open an interactive psql session in a kept lab
./pg-lab down <run>                    # remove containers and network for a kept lab
```

Exit codes:

- `0`: every expected failure and fix was seen (or `list` / `down` succeeded).
- `1`: a failure or fix did not appear, Docker failed, `--keep` was combined with `all`, or `down` found no such lab.
- `2`: invalid arguments or invalid `<run>` ID (must be 8 lowercase hex digits); Docker is not touched.

The first run pulls the digest-pinned `postgres:18.7-alpine` image (about 450 MB). After that, `pg-lab` runs offline
and each lesson takes roughly 10 to 40 seconds.

## Lessons

- **1. Table bloat** (`lessons/1-table-bloat.md`): an open `REPEATABLE READ` report prevents `VACUUM` from reclaiming
  dead tuples after three full-table updates; ending the report lets `VACUUM` free the dead rows so the next update
  reuses space. Autovacuum is disabled on the lesson table so the effect is visible.
- **2. The last seat, sold twice** (`lessons/2-last-seat.md`): two concurrent check-then-write buyers oversell one free
  seat (`2 booked, -1 free`); checking inside `UPDATE flight SET free = free - 1 WHERE free > 0 RETURNING 1` sells it
  once (`1 booked, 0 free`). Uses `pg_sleep(1)` to make the race reliable.
- **3. Too many connections** (`lessons/3-too-many-connections.md`): 40 concurrent requests overwhelm
  `max_connections=20` (3 slots are reserved for superusers); bounding concurrency to 5 serves all 40.
- **4. Lost commits** (`lessons/4-lost-commits.md`): `SIGKILL` drops confirmed inserts written with
  `synchronous_commit = off`; `synchronous_commit = on` preserves all 3 across the same crash. Uses
  `wal_writer_delay=10s` to widen the crash window.
- **5. Stale replica** (`lessons/5-stale-replica.md`): a newly inserted note is missing on a streaming replica delayed
  by `recovery_min_apply_delay=5s`; reading from the primary or waiting until `pg_last_wal_replay_lsn()` reaches the
  write LSN finds it.
- **6. The page that gets slower every week** (`lessons/6-slower-every-week.md`): a list of one customer's orders has
  no index and no limit, so its work grows with the table; `pg_stat_statements` names it, the plan shows the
  sequential scan, and an index in the query's order plus `LIMIT 20` keeps the work the same at twice the rows.

When explaining a lesson, mention the tuned setting above so learners do not mistake lab settings for production
defaults.

## Inspecting a kept lab from an agent

1. Start the lesson with `--keep`:

   ```bash
   ./pg-lab run 5 --keep
   ```

   Note the 8-hex-digit `<run>` ID printed in `Lab <run> is still running:`.

2. Query the database. `./pg-lab psql <run>` runs `docker exec -it`, which requires a TTY. In a non-interactive agent
   shell, run `psql` directly against the kept container instead:

   ```bash
   docker exec pg-lab-<run>-primary psql -X -U postgres -c "SELECT count(*) FROM note;"
   docker exec pg-lab-<run>-replica psql -X -U postgres -c "SELECT now() - pg_last_xact_replay_timestamp();"
   ```

   Only lesson 5 creates a `pg-lab-<run>-replica` container.

3. Always remove the lab when finished:

   ```bash
   ./pg-lab down <run>
   ```

## Safety and cleanup

- Every container runs with 384 MB RAM/swap, 1 CPU, 250 PIDs, `no-new-privileges`, and a 1 MB log cap on an
  `--internal` Docker network with no published ports and no internet egress.
- Lab databases accept connections without a password (`POSTGRES_HOST_AUTH_METHOD=trust`). Never load real or sensitive
  data into a lab container.
- Removal only touches containers (with `-v` volumes) and networks labelled `pg-lab.run=<run>`. If a process was killed
  abruptly (such as `kill -9`), check for leftovers and remove each by its run ID:

  ```bash
  docker ps -a --filter label=pg-lab.run
  ./pg-lab down <run>
  ```

## Verification and troubleshooting

- **Docker unavailable**: if `pg-lab` reports `docker is not installed` or `docker does not answer`, start Docker and
  verify the current user can access the Docker daemon.
- **Offline runner tests** (no Docker required): run `tests/test.sh`, which tests CLI parsing, container limits,
  label-only cleanup, and failure exit codes against a fake `docker` binary.
- **Contributing changes**: read `AGENTS.md` and run `tests/test.sh`, `./pg-lab run all`, and
  `uvx prek run --all-files`.
