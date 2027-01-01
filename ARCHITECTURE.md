# Architecture

`pg-lab` runs six self-contained PostgreSQL 18.7 failure-and-fix lessons in throwaway Docker containers on the
learner's machine. Each lesson provokes a concrete failure, checks that it happened, applies the fix, and checks that
the fix worked. Everything is plain bash (compatible with macOS bash 3.2 and BSD tools) calling the `docker` CLI, with
no daemon, web server, or published ports. See [docs/user-stories.md](docs/user-stories.md) for the supported
workflows.

Why containers are made and removed this way: [docs/decisions/](docs/decisions/D-261231-throwaway-containers.md).

Reviewed against the code on 2026-12-31.

## System context

```mermaid
flowchart LR
  user["Learner or CI"] -->|CLI commands| pglab["pg-lab (bash runner and lessons)"]
  pglab -->|docker CLI| docker["Local Docker Engine"]
  docker -.->|first pull only| registry["Container Registry (postgres:18.7-alpine by digest)"]
  tests["tests/test.sh"] -->|PATH override with fake docker| pglab
```

Once Docker has cached the digest-pinned PostgreSQL image, `pg-lab` runs offline. `tests/test.sh` tests the runner and
failure paths without Docker by putting a fake `docker` script first on `PATH`.

## Container and runtime layout

A single `./pg-lab run <1-6>` invocation allocates an 8-hex-digit run ID, creates an isolated `--internal` Docker
network and one primary container (plus a streaming replica when the lesson script contains `# Needs: replica`), exports
`PG_LAB_RUN`, and executes the lesson script as a child bash process. `./pg-lab run all` spawns a separate `pg-lab run`
process per lesson so every lesson has its own network, containers, and cleanup.

```mermaid
flowchart LR
  subgraph host["Host (bash)"]
    runner["pg-lab (runner)"]
    lib["lib.sh (shared helpers)"]
    lesson["lessons/N-name.sh"]
    runner -->|sources| lib
    lesson -->|sources| lib
    runner -->|spawns with PG_LAB_RUN| lesson
  end

  subgraph net["Docker internal network: pg-lab-RUN (label pg-lab.run=RUN)"]
    primary["pg-lab-RUN-primary (PostgreSQL 18.7)"]
    replica["pg-lab-RUN-replica (lesson 5 only, 5s replay delay)"]
    primary -->|streaming replication| replica
  end

  runner -->|create, start, rm by label| net
  lesson -->|docker exec psql / kill| primary
  lesson -->|docker exec psql| replica
```

## Codemap

- `pg-lab`: CLI runner (`list`, `run`, `psql`, `down`); container limits, network lifecycle, and cleanup traps.
- `lib.sh`: Pinned PostgreSQL 18.7 image digest, run label, `psql` helpers, readiness checks, `problem`, and `fix`.
- `lessons/1-table-bloat.{sh,md}`: Open `REPEATABLE READ` snapshot blocking `VACUUM` from reclaiming dead rows.
- `lessons/2-last-seat.{sh,md}`: Check-then-write race overselling one seat vs. atomic conditional `UPDATE`.
- `lessons/3-too-many-connections.{sh,md}`: 40 concurrent clients exceeding `max_connections=20` vs. bounded
  concurrency (`xargs -P 5`).
- `lessons/4-lost-commits.{sh,md}`: `SIGKILL` dropping confirmed `synchronous_commit = off` rows vs. `on`.
- `lessons/5-stale-replica.{sh,md}`: Delayed streaming replica (`5s`) missing a new write vs. primary read or LSN wait.
- `lessons/6-slower-every-week.{sh,md}`: a list query without index or limit, found in `pg_stat_statements`, vs. an
  index in the query's order plus `LIMIT`.
- `tests/test.sh`: Offline test suite running `pg-lab` against a fake `docker` binary on `PATH`.
- `skills/pg-lab/SKILL.md`: Agent Skills definition for AI coding agents using `pg-lab`.
- `.github/workflows/ci.yml`: CI pipeline running `prek` hooks, fake-docker tests (Linux and macOS), all six live
  lessons with a post-run leak check, and the `gate` job.
- `.github/workflows/release.yml`: on a `v*` tag, the tests and then the GitHub release.

## Invariants

- **Every claim is checked.** Lessons print outcomes only through `problem` and `fix` in `lib.sh`. If the observed
  value does not match the expected value, the lesson exits with code `1`.
- **Bounded, isolated containers.** Every container is created through `create` in `pg-lab` (never `docker run`) with
  `--memory 384m`, `--memory-swap 384m`, `--cpus 1`, `--pids-limit 250`, `--security-opt no-new-privileges`, a 1 MB log
  cap, and label `pg-lab.run=<run>`. No port is published and the network uses `--internal`.
- **Label-only cleanup.** `remove` deletes only containers (with `-v` volumes) and networks matching
  `label=pg-lab.run=<run>`. `check_run` restricts `<run>` to `^[0-9a-f]{8}$` before it can reach any Docker filter.
  `EXIT`, `INT`, and `TERM` traps clean up automatically unless `--keep` is set.
- **No host state outside containers.** Lessons write nothing outside the containers except temporary files removed on
  exit (lesson 1 captures background stderr via `mktemp`).
- **Pinned server image.** `lib.sh` pins `postgres:18.7-alpine` by SHA-256 digest; lesson pages link to the PostgreSQL
  18 documentation.
- **Bash 3.2 and BSD portability.** Scripts avoid bash 4+ features (no associative arrays, `mapfile`, or `${x^^}`) and
  are verified on both Linux and macOS in CI.
- **Documented failure tuning.** Settings altered to make failures reliable (`max_connections=20`,
  `wal_writer_delay=10s`, `recovery_min_apply_delay=5s`, `autovacuum_enabled=off`, `pg_sleep`) are stated on the
  corresponding lesson page.
