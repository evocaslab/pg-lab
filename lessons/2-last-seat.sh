#!/usr/bin/env bash
# The last seat, sold twice: two buyers check at the same moment and both get it
# Start it with `pg-lab run 2`. Explained in 2-last-seat.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

one_free_seat() {
  sql "${PRIMARY}" <<'SQL' >/dev/null
SET client_min_messages = warning;
DROP TABLE IF EXISTS flight, booking;
CREATE TABLE flight (free int NOT NULL);
CREATE TABLE booking (who text NOT NULL);
INSERT INTO flight VALUES (1);
SQL
}

# The second between the check and the write stands for the work a real program does there.
check_then_update() {
  sql "${PRIMARY}" -v who="$1" <<'SQL' >/dev/null
BEGIN;
SELECT free > 0 AS seat_is_free FROM flight \gset
SELECT pg_sleep(1);
\if :seat_is_free
  UPDATE flight SET free = free - 1;
  INSERT INTO booking VALUES (:'who');
\endif
COMMIT;
SQL
}

# The transaction stays open for the same second, so the other buyer really meets it.
check_inside_update() {
  sql "${PRIMARY}" -v who="$1" <<'SQL' >/dev/null
BEGIN;
WITH taken AS (UPDATE flight SET free = free - 1 WHERE free > 0 RETURNING 1)
INSERT INTO booking SELECT :'who' FROM taken;
SELECT pg_sleep(1);
COMMIT;
SQL
}

# two_buyers <function>: two sessions at once.
two_buyers() {
  "$1" ann &
  local ann=$!
  "$1" bob &
  local bob=$!
  wait "${ann}"
  wait "${bob}"
}

result() { value "${PRIMARY}" "SELECT (SELECT count(*) FROM booking) || ' booked, ' || free || ' free' FROM flight"; }

title "2. The last seat, sold twice"
# On a busy machine the second buyer may come over a second late and find the seat gone; then try again.
for _ in 1 2 3 4 5; do
  one_free_seat
  two_buyers check_then_update
  sold="$(result)"
  [[ "${sold}" != "2 booked, -1 free" ]] || break
done
problem "one seat, two buyers who check first and write later" "${sold}" "2 booked, -1 free"

one_free_seat
two_buyers check_inside_update
fix "the check is part of the UPDATE" "$(result)" "1 booked, 0 free"
