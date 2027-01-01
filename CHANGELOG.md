# Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Lesson 6, the page that gets slower every week: a missing index and a list without a limit, found with
  `pg_stat_statements` and the plan, then fixed.

### Fixed

- Lesson 2's "Look yourself" now tells the reader to set `flight.free` back to 1 before the two transactions, so the
  second `UPDATE` actually waits for the row lock.

## [0.1.0] - 2026-12-31

### Added

- Five lessons on PostgreSQL 18: table bloat, the last seat sold twice, too many connections, lost commits, stale
  replica. Each shows the failure and the fix, and exits with code 1 when one of them does not appear.
- `pg-lab list`, `run`, `run --keep`, `psql` and `down`.
- Agent skill (`skills/pg-lab/SKILL.md`) and a "Use with AI agents" section in the README.

### Fixed

- `run all`, `psql` and `down` say that Docker is missing or does not answer; extra arguments are refused as wrong
  usage.
