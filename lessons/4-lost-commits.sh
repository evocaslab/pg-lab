#!/usr/bin/env bash
# Lost commits: the server confirmed the orders, and after a crash they are gone
# Start it with `pg-lab run 4`. Explained in 4-lost-commits.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

# SIGKILL ends every PostgreSQL process at once, with no chance to write anything.
crash() {
  docker kill -s KILL "${PRIMARY}" >/dev/null
  docker start "${PRIMARY}" >/dev/null
  wait_ready "${PRIMARY}"
}

# order_then_crash <on|off>: three confirmed orders, then the crash; prints how many are left.
order_then_crash() {
  sql "${PRIMARY}" <<'SQL' >/dev/null
SET client_min_messages = warning;
DROP TABLE IF EXISTS orders;
CREATE TABLE orders (id int);
CHECKPOINT;
SQL
  # Each INSERT is a transaction of its own. ON_ERROR_STOP is on, so all three were confirmed.
  sql "${PRIMARY}" <<SQL >/dev/null
SET synchronous_commit = $1;
INSERT INTO orders VALUES (1);
INSERT INTO orders VALUES (2);
INSERT INTO orders VALUES (3);
SQL
  crash
  value "${PRIMARY}" "SELECT count(*) FROM orders"
}

title "4. Lost commits"
echo "Three orders are confirmed with synchronous_commit = off, then the server crashes."
# The log may reach the disk just before the crash; then try again.
left=3
for _ in 1 2 3 4 5; do
  left="$(order_then_crash off)"
  [[ ${left} == 3 ]] || break
done
[[ ${left} =~ ^[0-3]$ ]] || die "expected an order count from 0 to 3 after the restart, got '${left}'"
echo "Orders left after the restart: ${left} of 3."
problem "confirmed orders are missing" "$([[ ${left} -lt 3 ]] && echo yes || echo no)" yes
fix "synchronous_commit = on (the default), the same crash, orders left" "$(order_then_crash on)" 3
