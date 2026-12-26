# shellcheck shell=bash
# Shared by pg-lab and the lessons. Works in bash 3.2, the one macOS ships.
# SC2034: the names below are read by the scripts that source this file.
# shellcheck disable=SC2034

# PostgreSQL 18.7, pinned by digest: every learner gets the same server.
IMAGE="postgres:18.7-alpine@sha256:8b91ad9fee480dd9c050dd82285299bd6922db2a7cf19afb00fdb936ec561ce5"
# What a run creates carries this label with the run's id; only that is ever removed.
LABEL="pg-lab.run"

die() {
  echo "pg-lab: $*" >&2
  exit 1
}

# use_run <run>: the names of that run's network and containers.
use_run() {
  NET="pg-lab-$1"
  PRIMARY="pg-lab-$1-primary"
  REPLICA="pg-lab-$1-replica"
}

# sql <container> [psql args...]: psql in the container, the SQL from the arguments or from stdin.
sql() {
  local container="$1"
  shift
  docker exec -i "${container}" psql -X -q -v ON_ERROR_STOP=1 -U postgres "$@"
}

# value <container> <query>: one value, no headers.
value() {
  sql "$1" -At -c "$2"
}

running() {
  [[ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" == true ]]
}

# wait_ready <container>: until it accepts TCP connections (while it sets itself up, it listens on a socket only).
wait_ready() {
  local tries=0
  until docker exec "$1" pg_isready -q -h 127.0.0.1 -U postgres 2>/dev/null; do
    tries=$((tries + 1))
    if [[ "${tries}" -ge 120 ]] || ! running "$1"; then
      docker logs --tail 5 "$1" >&2 || true
      die "$1 did not start; its last log lines are above"
    fi
    sleep 0.5
  done
}

title() {
  printf '\n== %s ==\n' "$*"
}

# problem <label> <got> <want> and fix <label> <got> <want>: say what was seen, or end the lesson with exit code 1.
problem() { seen "PROBLEM" "$@"; }
fix() { seen "FIX" "$@"; }
seen() {
  [[ "$3" == "$4" ]] || die "$1 not seen. $2: got '$3', expected '$4'"
  echo "$1: $2: $3"
}

# A lesson is started by pg-lab, which names the run.
if [[ -n "${PG_LAB_RUN:-}" ]]; then use_run "${PG_LAB_RUN}"; fi
