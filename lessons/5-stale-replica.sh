#!/usr/bin/env bash
# Stale replica: a note is saved, and the next page says that it does not exist
# Start it with `pg-lab run 5`. Explained in 5-stale-replica.md.
# Needs: replica
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

position() { value "${PRIMARY}" "SELECT pg_current_wal_lsn()"; }
notes_on() { value "$1" "SELECT count(*) FROM note"; }

# wait_for <position>: until the replica has applied the log up to there. Many short queries on purpose:
# one long query on a replica can itself hold back what it waits for.
wait_for() {
  local tries=0
  until [[ "$(value "${REPLICA}" "SELECT pg_last_wal_replay_lsn() >= '$1'::pg_lsn")" == t ]]; do
    tries=$((tries + 1))
    [[ "${tries}" -lt 300 ]] || die "the replica did not catch up"
    sleep 0.2
  done
}

title "5. Stale replica"
echo "The replica applies every change 5 seconds late, on purpose."
value "${PRIMARY}" "CREATE TABLE note (body text)" >/dev/null
created="$(position)"
wait_for "${created}"

value "${PRIMARY}" "INSERT INTO note VALUES ('saved')" >/dev/null
written="$(position)"
problem "saved on the primary, read at once from the replica, notes found" "$(notes_on "${REPLICA}")" 0
fix "read your own write from the primary, notes found" "$(notes_on "${PRIMARY}")" 1
wait_for "${written}"
fix "or wait until the replica has reached the write, notes found" "$(notes_on "${REPLICA}")" 1
