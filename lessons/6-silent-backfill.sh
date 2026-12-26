#!/usr/bin/env bash
# Silent backfill: an UPDATE of every row reports success and changes nothing
# Start it with `pg-lab run 6`. Explained in 6-silent-backfill.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

# backfill <role> <statement before it>: exit code and output of psql; the server's word for the UPDATE is "UPDATE <rows>".
backfill() {
  docker exec -i "${PRIMARY}" psql -X -v ON_ERROR_STOP=1 -U "$1" -d postgres 2>&1 <<SQL
$2
UPDATE invoice SET currency = 'EUR' WHERE currency IS NULL;
SQL
}
left() { value "${PRIMARY}" "SELECT count(*) FROM invoice WHERE currency IS NULL"; }
last_line() { printf '%s\n' "$1" | tail -n 1; }

title "6. Silent backfill"
sql "${PRIMARY}" <<'SQL' >/dev/null
CREATE ROLE owner LOGIN;
CREATE ROLE backfill LOGIN BYPASSRLS;
CREATE TABLE invoice (id int, tenant int NOT NULL, currency text);
INSERT INTO invoice VALUES (1, 1, NULL), (2, 1, NULL), (3, 2, NULL);
ALTER TABLE invoice OWNER TO owner;
GRANT SELECT, UPDATE ON invoice TO backfill;
-- Each customer sees only their own rows, and FORCE holds the table's owner to the same rule.
CREATE POLICY own_rows ON invoice USING (tenant = current_setting('app.tenant', true)::int);
ALTER TABLE invoice ENABLE ROW LEVEL SECURITY, FORCE ROW LEVEL SECURITY;
SQL
echo "Three invoices have no currency. The table's owner fills it in, for all customers at once."

code=0
answer="$(backfill owner "")" || code=$?
problem "the UPDATE ends without an error, exit code of psql" "${code}" 0
problem "what the server answers" "$(last_line "${answer}")" "UPDATE 0"
problem "invoices still without a currency" "$(left)" 3

code=0
answer="$(backfill owner "SET row_security = off;")" || code=$?
case "${answer}" in
  *"query would be affected by row-level security policy"*) said=yes ;;
  *) said="${answer}" ;;
esac
fix "with row_security = off the same UPDATE fails and names the policy" "${said}, exit code ${code}" "yes, exit code 3"

answer="$(backfill backfill "")"
fix "a role with BYPASSRLS runs it, the server answers" "$(last_line "${answer}")" "UPDATE 3"
fix "invoices still without a currency" "$(left)" 0
