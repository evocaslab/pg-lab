#!/usr/bin/env bash
# Too many connections: a burst of requests, and the server turns some of them away
# Start it with `pg-lab run 3`. Explained in 3-too-many-connections.md.
set -euo pipefail
shopt -s inherit_errexit 2>/dev/null || true # bash 4.4+: set -e inside $(...) too
# shellcheck source-path=SCRIPTDIR source=../lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/lib.sh"

title "3. Too many connections"
# An ordinary role: the last three connections are kept for superusers.
value "${PRIMARY}" "CREATE ROLE app LOGIN" >/dev/null

# requests <at once>: 40 requests that each hold a connection for 2 seconds; one word per request:
# served, refused (the server has no connection left) or failed (anything else).
requests() {
  # shellcheck disable=SC2016 # expands inside the container
  docker exec "${PRIMARY}" sh -c 'seq 40 | xargs -P "$0" -I{} sh -c '\''
    if out=$(psql -X -U app -d postgres -c "SELECT pg_sleep(2)" 2>&1); then echo served; else
      case "$out" in *"connection slots"* | *"too many clients"*) echo refused ;; *) echo failed ;; esac
    fi'\''' "$1"
}
# count <word> <answers>
count() { printf '%s\n' "$2" | grep -c "^$1\$" || true; }

echo "The server allows $(value "${PRIMARY}" "SHOW max_connections") connections, 3 of them only for a superuser."
answers="$(requests 40)"
served="$(count served "${answers}")"
refused="$(count refused "${answers}")"
echo "40 requests at the same time, one connection each: ${served} served, ${refused} refused."
problem "the server refused some of them" "$([[ "${refused}" -gt 0 ]] && echo yes || echo no)" yes
problem "requests that got one of the two answers" "$((served + refused))" 40

fix "the same 40 requests, at most 5 at a time, served" "$(count served "$(requests 5)")" 40
