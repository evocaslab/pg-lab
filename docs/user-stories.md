# User stories

What learners, contributors, and CI can do with `pg-lab` today. See [ARCHITECTURE.md](../ARCHITECTURE.md) for how the
runner and containers implement these flows.

## Learner

### Browse the available lessons

As a learner, I want to list the lessons and their one-line summaries so that I can choose which failure to run.

- Command: `./pg-lab list`
- Behavior: prints the lesson number and second-line summary from each `lessons/[1-5]-*.sh` script without touching
  Docker, and exits `0`.

### Watch one PostgreSQL failure and its fix

As a learner, I want to run a single lesson in a throwaway PostgreSQL container so that I can observe the failure and
verify the fix on my own machine.

- Command: `./pg-lab run <1-5>`
- Behavior: checks that `docker` is installed and answering, starts a labelled `--internal` network and a PostgreSQL
  18.7 primary container (plus a streaming replica for lesson 5), executes the lesson script, prints checked `PROBLEM:`
  and `FIX:` results, and removes the lab on exit.
- Exit codes: `0` when every failure and fix is observed, `1` when an assertion or Docker fails, `2` on invalid
  arguments (without calling Docker).

Implemented lessons:

- **1. Table bloat**: an open `REPEATABLE READ` report prevents `VACUUM` from reclaiming dead tuples; ending the report
  lets `VACUUM` reclaim them so the next update reuses space.
- **2. The last seat, sold twice**: two concurrent read-then-write buyers oversell one free seat (`2 booked, -1 free`);
  moving the check into `UPDATE ... WHERE free > 0 RETURNING 1` sells it once (`1 booked, 0 free`).
- **3. Too many connections**: 40 concurrent requests exhaust `max_connections=20` (with 3 superuser-reserved slots);
  bounding concurrency to 5 serves all 40 requests.
- **4. Lost commits**: `SIGKILL` drops confirmed orders written with `synchronous_commit = off`; with
  `synchronous_commit = on` all 3 survive the same crash.
- **5. Stale replica**: a newly inserted note is missing on a 5-second-delayed replica; reading from the primary or
  waiting until `pg_last_wal_replay_lsn()` reaches the write LSN finds it.

### Run all lessons in sequence

As a learner, I want to run all five lessons with one command so that I can watch or verify the entire set at once.

- Command: `./pg-lab run all`
- Behavior: runs each lesson (`1` through `5`) in its own `pg-lab run` child process with separate containers and
  cleanup. If one lesson fails, the rest still run and the command exits `1` listing the failed lesson numbers. Ctrl-C
  stops the remaining lessons with exit code `130`. Combining `all` with `--keep` exits `1`.

### Inspect a database interactively after a lesson

As a learner, I want to keep a lesson's containers running and open a `psql` session so that I can run the "Look
yourself" queries from the lesson page.

- Commands: `./pg-lab run <1-5> --keep`, then `./pg-lab psql <run>` (or `./pg-lab psql <run> replica` for lesson 5)
- Behavior: `--keep` skips automatic teardown and prints the exact `psql` and `down` commands for the 8-hex-digit run
  ID. `pg-lab psql` validates the run ID, checks that the target container is running, and attaches an interactive
  `psql -U postgres` session.

### Remove a kept or leftover lab safely

As a learner, I want to tear down a lab I kept (or one left behind by `kill -9` or a reboot) without affecting any
other Docker containers or networks.

- Command: `./pg-lab down <run>`
- Behavior: validates `<run>` against `^[0-9a-f]{8}$` and deletes only containers (with their anonymous volumes) and
  networks labelled `pg-lab.run=<run>`. Exits `0` after removal, `1` if no such lab exists or removal fails, and `2` on
  an invalid run ID.

### Read why the failure happens and what the lab tuned

As a learner, I want a short companion page for each lesson so that I understand the underlying PostgreSQL mechanism,
which settings were tuned to reproduce it reliably, what the fix does and does not solve, and where to read the
PostgreSQL 18 documentation.

- Files: `lessons/1-table-bloat.md` through `lessons/5-stale-replica.md`, linked from [README.md](../README.md).

### Run safely on a personal machine

As a learner, I want each lesson to stay isolated and resource-bounded so that it cannot slow down my machine, expose a
database port, or leave files behind.

- Behavior: every container runs with 384 MB RAM/swap, 1 CPU, 250 PIDs, `no-new-privileges`, a 1 MB log cap, no
  published ports, and an `--internal` network with no internet egress. Cleanup runs on normal exit, errors, `INT`, and
  `TERM`.

## Contributor and CI

### Test the runner without Docker

As a contributor, I want a fast offline test suite so that I can verify CLI parsing, container limits, label-only
cleanup, and failure exit codes in a few seconds on Linux or macOS.

- Command: `tests/test.sh`
- Behavior: uses a fake `docker` script on `PATH` to assert exit codes, resource-limit flags, absence of `-p` and
  `docker run`, label-scoped removal, `--keep`, `down`, `list`, and invalid usage.

### Verify every change automatically in CI

As a maintainer, I want pull requests, pushes to `main`, and a weekly scheduled run to check formatting, shell linting,
fake-docker tests, and all five real lessons so that code or environment regressions do not go unnoticed.

- Workflow: `.github/workflows/ci.yml`
- Behavior: runs `uvx prek run --all-files`, `/bin/bash tests/test.sh` on `ubuntu-latest` and `macos-latest`,
  `./pg-lab run all` on `ubuntu-latest` followed by a leak check on `label=pg-lab.run`, and reports the combined result
  in the `gate` job. While the repository is private the Ubuntu jobs run on our own runners; the macOS leg and the
  lessons job (it needs Docker) stay on GitHub-hosted ones.
