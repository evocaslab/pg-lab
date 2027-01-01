#!/usr/bin/env bash
# Tests of the runner and of "exit 1 when the failure or the fix is not seen". They need no Docker: a fake `docker`
# logs every call and gives the answers a test asks for. The real proof is `pg-lab run all`.
#
# Usage: tests/test.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
failures=0
code=0

mkdir "${work}/bin"
# The settings a test may give: EARLY, OWN, LATE (lesson 5: notes on the replica at once, on the primary, on the replica
# later), NO_CREATE (docker create fails), NO_REMOVE (docker rm fails), NOTHING_LEFT (no container carries the label).
cat >"${work}/bin/docker" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >>"${FAKE_LOG}"
case "$*" in
  info) [[ -z "${NO_DAEMON:-}" ]] || exit 1 ;;
  "create "*) [[ -z "${NO_CREATE:-}" ]] || exit 1 ;;
  "rm "*) [[ -z "${NO_REMOVE:-}" ]] || exit 1 ;;
  "ps -aq --filter label=pg-lab.run="*) [[ -n "${NOTHING_LEFT:-}" ]] || echo container-of-this-run ;;
  "network ls -q --filter label=pg-lab.run="*) [[ -n "${NOTHING_LEFT:-}" ]] || echo network-of-this-run ;;
  "inspect "*) echo true ;;
  *pg_last_wal_replay_lsn*) echo t ;;
  *-replica*"count(*) FROM note"*)
    if [[ -e "${FAKE_LOG}.asked" ]]; then echo "${LATE:-1}"; else echo "${EARLY:-0}"; fi
    touch "${FAKE_LOG}.asked"
    ;;
  *-primary*"count(*) FROM note"*) echo "${OWN:-1}" ;;
  *"count(*) FROM pg_stat_activity"*) echo 0 ;;
  "exec -i "*" postgres")
    # SQL on stdin: the long report of lesson 1 cannot connect.
    if grep -q long_report; then
      echo "FATAL: no connection for the report" >&2
      exit 2
    fi
    ;;
esac
FAKE
chmod +x "${work}/bin/docker"

# lab <args...>: pg-lab with the fake docker; sets code, writes ${work}/out and ${work}/log.
lab() {
  rm -f "${work}/log" "${work}/log.asked"
  : >"${work}/log"
  code=0
  FAKE_LOG="${work}/log" PATH="${work}/bin:${PATH}" "${BASH}" "${root}/pg-lab" "$@" >"${work}/out" 2>&1 || code=$?
}

check() {
  local label="$1"
  shift
  if "$@"; then echo "ok    ${label}"; else
    echo "FAIL  ${label}"
    sed 's/^/      | /' "${work}/out"
    failures=$((failures + 1))
  fi
}
exits() { [[ ${code} == "$1" ]]; }
says() { grep -qF -- "$1" "${work}/out"; }
silent_about() { ! says "$1"; }
called() { grep -qF -- "$1" "${work}/log"; }
not_called() { ! called "$1"; }
queried_run() {
  grep -qxF -- "ps -aq --filter label=pg-lab.run=$1" "${work}/log" &&
    grep -qxF -- "network ls -q --filter label=pg-lab.run=$1" "${work}/log"
}

lab run 5
check "a lesson that shows the failure and the fix exits 0" exits 0
limited() {
  local flag
  [[ "$(grep -c '^create ' "${work}/log")" == 2 ]] || return 1
  for flag in "--memory " "--memory-swap " "--cpus " "--pids-limit "; do
    [[ "$(grep '^create ' "${work}/log" | grep -cF -- "${flag}")" == 2 ]] || return 1
  done
}
check "both containers have memory, CPU and process limits" limited
check "no container is started past the limits" not_called "run "
check "no port is published" not_called "-p "
removals() { [[ "$(grep -E '^(rm|network rm) ' "${work}/log")" == "rm -f -v container-of-this-run
network rm network-of-this-run" ]]; }
labelled_removals() {
  local run
  run="$(sed -n 's/^Starting a throwaway PostgreSQL (lab \([0-9a-f]\{8\}\)) \.\.\.$/\1/p' "${work}/out")"
  [[ -n ${run} ]] &&
    [[ "$(grep -c "^create .* --label pg-lab\.run=${run} " "${work}/log")" == 2 ]] &&
    grep -qxF -- "network create --internal --label pg-lab.run=${run} pg-lab-${run}" "${work}/log" &&
    queried_run "${run}" && removals
}
check "only what carries the label of this run is removed" labelled_removals

EARLY=1 lab run 5
check "the failure does not appear: exit 1" exits 1
check "the failure does not appear: it says so" says "PROBLEM not seen"
check "the failure does not appear: the lab is removed" removals

OWN=0 lab run 5
check "the first fix does not work: exit 1" exits 1
check "the first fix does not work: it says so" says "FIX not seen"

LATE=0 lab run 5
check "the second fix does not work: exit 1" exits 1

for lesson in 1 2 3 6; do
  lab run "${lesson}"
  check "lesson ${lesson}, a server that gives no answers: exit 1" exits 1
done

lab run 4
check "lesson 4, a server that gives no answers: exit 1" exits 1
check "lesson 4, a server that gives no answers: it says why" says "expected an order count from 0 to 3"
check "lesson 4, a server that gives no answers: no order count is reported" silent_about "Orders left after the restart:"
check "lesson 4, a server that gives no answers: no orders are claimed missing" silent_about "PROBLEM:"

lab run 1
check "lesson 1, the report never starts: it says why" says "the long report did not start: FATAL: no connection"

lab run all
check "run all, some lessons fail: exit 1" exits 1
check "run all, some lessons fail: it names them and still runs the last one" says "what they claim: 1 2 3 4 6"

NO_CREATE=1 lab run 2
check "a container cannot be created: exit 1" exits 1
check "a container cannot be created: what exists is removed" removals

NO_REMOVE=1 lab run 5
check "the lab cannot be removed: exit 1" exits 1
check "the lab cannot be removed: it gives the command" says "pg-lab down "

lab run 5 --keep
check "--keep exits 0" exits 0
check "--keep removes nothing" not_called "rm "
check "--keep says how to remove the lab" says "pg-lab down "

lab down 0123abcd
named_lab_removed() { exits 0 && queried_run 0123abcd && removals; }
check "down removes the named lab" named_lab_removed
NOTHING_LEFT=1 lab down 0123abcd
check "down of an unknown lab: exit 1" exits 1

for command in "run all" "psql 0123abcd" "down 0123abcd"; do
  # shellcheck disable=SC2086 # the words are the arguments
  NO_DAEMON=1 lab ${command}
  check "'${command}' without the Docker daemon: exit 1" exits 1
  check "'${command}' without the Docker daemon: it says that Docker does not answer" says "docker does not answer"
  check "'${command}' without the Docker daemon: nothing else is claimed" test "$(wc -l <"${work}/out")" -eq 1
done

for wrong in "" "run" "run 7" "run 1 2" "down" "down *" "down 0123abcd,x" "psql" "nonsense" "list x" \
  "down 0123abcd x" "psql 0123abcd primary x"; do
  # shellcheck disable=SC2086 # the words are the arguments; * is quoted by set -f
  set -f && lab ${wrong} && set +f
  check "wrong usage '${wrong}': exit 2" exits 2
  check "wrong usage '${wrong}': docker is not touched" test ! -s "${work}/log"
done

lab list
named_lessons() {
  local number
  [[ "$(wc -l <"${work}/out")" -eq 6 ]] || return 1
  for number in 1 2 3 4 5 6; do
    grep -q "^${number}  [[:space:]]*[^[:space:]]" "${work}/out" || return 1
  done
}
check "list names six lessons" named_lessons

echo
[[ ${failures} == 0 ]] || {
  echo "${failures} failed"
  exit 1
}
echo "all passed"
