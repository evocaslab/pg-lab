#!/usr/bin/env bash
# The page that gets slower every week: no index, no limit, and more rows each week
# Start it with `pg-lab run 6`. Explained in 6-slower-every-week.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

# The page "my orders" of one customer, as the program sends it.
PAGE="SELECT id, placed_at, total FROM purchase WHERE customer_id = 7 ORDER BY placed_at DESC, id DESC"

# add_orders <first> <last>: one order a minute, spread over 1000 customers.
add_orders() {
  sql "${PRIMARY}" -v first="$1" -v last="$2" <<'SQL' >/dev/null
INSERT INTO purchase
SELECT g, g % 1000, timestamptz '2026-01-05 00:00+00' + g * interval '1 minute', g % 90 + 10, repeat('x', 60)
FROM generate_series(:first::int, :last::int) g;
ANALYZE purchase;
SQL
}

# open_page <query>: run it once with clean statistics, then set `blocks` (8 kB pages it touched) and `rows`.
open_page() {
  value "${PRIMARY}" "SELECT pg_stat_statements_reset()" >/dev/null
  value "${PRIMARY}" "$1" >/dev/null
  local seen
  seen="$(value "${PRIMARY}" "SELECT shared_blks_hit + shared_blks_read, rows FROM pg_stat_statements WHERE query LIKE '%FROM purchase WHERE customer_id%'")"
  blocks="${seen%%|*}"
  rows="${seen##*|}"
}

plan() { value "${PRIMARY}" "EXPLAIN (COSTS OFF) $1"; }
# reads_whole_table <query>: yes or no, from the plan.
reads_whole_table() {
  local text
  text="$(plan "$1")"
  if [[ -z ${text} ]]; then echo unknown; elif [[ ${text} == *"Seq Scan on purchase"* ]]; then echo yes; else echo no; fi
}
yes_if() { if [[ $1 -gt $2 ]]; then echo yes; else echo no; fi; }

title "6. The page that gets slower every week"
sql "${PRIMARY}" <<'SQL' >/dev/null
CREATE EXTENSION pg_stat_statements;
CREATE TABLE purchase (
  id int PRIMARY KEY, customer_id int NOT NULL, placed_at timestamptz NOT NULL, total int NOT NULL, note text NOT NULL
);
SQL
add_orders 1 10000
open_page "${PAGE}"
first_blocks="${blocks}"
first_rows="${rows}"
echo "Week 1, 10000 orders: the page touches ${blocks} blocks to show ${rows} rows."
add_orders 10001 200000
open_page "${PAGE}"
late_blocks="${blocks}"
echo "Week 20, 200000 orders: the same page touches ${blocks} blocks to show ${rows} rows."
problem "the same page does over ten times the work" "$(yes_if "${late_blocks}" "$((first_blocks * 10))")" yes

echo "An hour of traffic: 20 visits of the page, 200 quick lookups by id. Which statement took the most time?"
value "${PRIMARY}" "SELECT pg_stat_statements_reset()" >/dev/null
{
  i=0
  while [[ ${i} -lt 200 ]]; do
    echo "SELECT total FROM purchase WHERE id = ${i};"
    [[ $((i % 10)) != 0 ]] || echo "${PAGE};"
    i=$((i + 1))
  done
} | sql "${PRIMARY}" >/dev/null
top="$(value "${PRIMARY}" "SELECT calls || ' calls: ' || query FROM pg_stat_statements WHERE query LIKE '%FROM purchase%' ORDER BY total_exec_time DESC LIMIT 1")"
echo "  ${top}"
problem "pg_stat_statements puts the page first, with a tenth of the calls" "${top%%:*}" "20 calls"
problem "its plan reads the whole table" "$(reads_whole_table "${PAGE}")" yes

value "${PRIMARY}" "CREATE INDEX purchase_page ON purchase (customer_id, placed_at DESC, id DESC)" >/dev/null
open_page "${PAGE}"
echo "With an index on (customer_id, placed_at, id): ${blocks} blocks, ${rows} rows."
fix "the plan reads the whole table" "$(reads_whole_table "${PAGE}")" no
problem "the list still grows: over ten times the rows of week 1" "$(yes_if "${rows}" "$((first_rows * 10))")" yes

open_page "${PAGE} LIMIT 20"
echo "With LIMIT 20 as well: ${blocks} blocks, ${rows} rows."
fix "rows on the page, however many there are" "${rows}" 20
add_orders 200001 400000
before="${blocks}"
open_page "${PAGE} LIMIT 20"
echo "Week 40, 400000 orders: ${blocks} blocks, ${rows} rows."
fix "twice the orders cost the page over 5 more blocks" "$(yes_if "${blocks}" "$((before + 5))")" no
