#!/usr/bin/env bash
# Stale statement: a migration adds a column, and the program that is still running starts to fail
# Start it with `pg-lab run 7`. Explained in 7-stale-statement.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

# program <columns>: a program that prepares its query once and keeps the connection. Between its two reads another
# session runs the migration (\! starts a second psql). Prints the result of the second read: the name, or the error.
program() {
  sql "${PRIMARY}" <<'SQL' >/dev/null
SET client_min_messages = warning;
DROP TABLE IF EXISTS account;
CREATE TABLE account (id int, name text);
INSERT INTO account VALUES (1, 'ann');
SQL
  docker exec -i "${PRIMARY}" psql -X -q -At -U postgres 2>&1 <<SQL
PREPARE find_account AS SELECT $1 FROM account WHERE id = 1;
EXECUTE find_account \g /dev/null
\! psql -X -q -U postgres -c "ALTER TABLE account ADD COLUMN email text"
EXECUTE find_account;
SQL
}
columns() { value "${PRIMARY}" "SELECT count(*) FROM pg_attribute WHERE attrelid = 'account'::regclass AND attnum > 0"; }

title "7. Stale statement"
echo "A program has prepared its query. A migration adds a column, and the program asks again."
problem "SELECT *, after the migration" "$(program "*")" "ERROR:  cached plan must not change result type"
fix "SELECT id, name, after the same migration" "$(program "id, name")" "1|ann"
fix "and the migration did run, columns in the table" "$(columns)" 3
