#!/usr/bin/env bash
# Table bloat: a table grows although it holds no more rows, and VACUUM cannot help
# Start it with `pg-lab run 1`. Explained in 1-table-bloat.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

size() { value "${PRIMARY}" "SELECT pg_size_pretty(pg_relation_size('item'))"; }
bytes() { value "${PRIMARY}" "SELECT pg_relation_size('item')"; }
dead_rows() { value "${PRIMARY}" "SELECT dead_tuple_count FROM pgstattuple('item')"; }
update_all() { value "${PRIMARY}" "UPDATE item SET n = n + 1" >/dev/null; }

title "1. Table bloat"
# Autovacuum is off for this one table, so that only the lesson decides when VACUUM runs.
sql "${PRIMARY}" <<'SQL' >/dev/null
CREATE EXTENSION pgstattuple;
CREATE TABLE item (id int PRIMARY KEY, n int NOT NULL) WITH (autovacuum_enabled = off);
INSERT INTO item SELECT g, 0 FROM generate_series(1, 100000) g;
SQL
first="$(bytes)"
echo "100000 rows take $(size)."

# A report that stays open. Its snapshot may still need every old row version.
# Its errors are kept aside: the lesson ends it below on purpose, and shows them only if it never started.
errors="$(mktemp)"
trap 'rm -f "${errors}"' EXIT
sql "${PRIMARY}" <<'SQL' >/dev/null 2>"${errors}" &
SET application_name = 'long_report';
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) FROM item;
SELECT pg_sleep(120);
COMMIT;
SQL
report=$!
report_is_open() {
  [[ "$(value "${PRIMARY}" "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'long_report' AND wait_event = 'PgSleep'")" == 1 ]]
}
tries=0
until report_is_open; do
  tries=$((tries + 1))
  if [[ "${tries}" -ge 100 ]] || ! kill -0 "${report}" 2>/dev/null; then
    die "the long report did not start: $(cat "${errors}")"
  fi
  sleep 0.1
done

echo "A report is open. Every row is updated three times, then VACUUM runs."
update_all
update_all
update_all
value "${PRIMARY}" "VACUUM item" >/dev/null
bloated="$(bytes)"
dead="$(dead_rows)"
echo "The table takes $(size) now and holds ${dead} dead rows."
problem "VACUUM could not remove the dead rows" "$([[ "${dead}" -gt 0 ]] && echo yes || echo no)" yes
problem "the same 100000 rows take over three times the space" "$([[ "${bloated}" -gt $((first * 3)) ]] && echo yes || echo no)" yes

value "${PRIMARY}" "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE application_name = 'long_report'" >/dev/null
wait "${report}" || true
value "${PRIMARY}" "VACUUM item" >/dev/null
fix "the report has ended, VACUUM again, dead rows left" "$(dead_rows)" 0
before="$(bytes)"
update_all
fix "the next update reuses the free space, bytes added to the table" "$(($(bytes) - before))" 0
echo "The table still takes $(size): VACUUM frees space inside the file, it seldom makes the file smaller."
