#!/usr/bin/env bash
# Waiting migration: it has not started yet, and already nobody can read the table
# Start it with `pg-lab run 8`. Explained in 8-waiting-migration.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

messages="$(mktemp)"
trap 'rm -f "${messages}"' EXIT

# wait_until <application> <what it waits for> <process>: until that session waits there.
wait_until() {
  local tries=0
  until [[ "$(value "${PRIMARY}" "SELECT count(*) FROM pg_stat_activity WHERE application_name = '$1' AND '$2' IN (wait_event, wait_event_type)")" == 1 ]]; do
    tries=$((tries + 1))
    if [[ ${tries} -ge 100 ]] || ! kill -0 "$3" 2>/dev/null; then
      die "the $1 did not get to its place: $(cat "${messages}")"
    fi
    sleep 0.1
  done
}
stop() { value "${PRIMARY}" "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE application_name = '$1'" >/dev/null; }

# migrate <column> <statement before it>
migrate() {
  sql "${PRIMARY}" >/dev/null 2>"${messages}" <<SQL
SET application_name = 'migration';
$2
ALTER TABLE item ADD COLUMN $1 text;
SQL
}
# A reader that gives up after 8 seconds: the rows it counts, or the error.
read_table() { value "${PRIMARY}" "SET statement_timeout = '8s'; SELECT count(*) FROM item" 2>&1 || true; }

title "8. Waiting migration"
value "${PRIMARY}" "CREATE TABLE item AS SELECT g AS id FROM generate_series(1, 1000) g" >/dev/null
sql "${PRIMARY}" <<'SQL' >/dev/null 2>"${messages}" &
SET application_name = 'report';
BEGIN;
SELECT count(*) FROM item;
SELECT pg_sleep(300);
SQL
report=$!
wait_until report PgSleep "${report}"
seen "BEFORE" "a long report has read the table and is still open; another reader gets, rows" "$(read_table)" 1000

migrate color "" &
migration=$!
wait_until migration Lock "${migration}"
problem "a migration waits for the report; the same reader gets" "$(read_table)" "ERROR:  canceling statement due to statement timeout"
stop migration
wait "${migration}" || true

migrate color "SET lock_timeout = '3s';" &
migration=$!
wait_until migration Lock "${migration}"
fix "the migration has a lock_timeout of 3 seconds; the reader waits a little and gets, rows" "$(read_table)" 1000
code=0
wait "${migration}" || code=$?
case "$(cat "${messages}")" in
  *"canceling statement due to lock timeout"*) gave_up=yes ;;
  *) gave_up=no ;;
esac
fix "the migration gave up, exit code ${code}" "${gave_up}" yes

stop report
wait "${report}" || true
code=0
migrate color "SET lock_timeout = '3s';" || code=$?
fix "the report has ended, the migration again, exit code" "${code}" 0
