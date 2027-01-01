# pg-lab: instructions for AI agents

`pg-lab` is the runner, `lib.sh` holds what it shares with the lessons, and `lessons/` holds each lesson as a numbered
script with a page of the same name.

## Commands

- `tests/test.sh`: the runner against a fake `docker`, a few seconds, no Docker needed.
- `./pg-lab run <1-6>`: one lesson for real. `./pg-lab run all`: all of them, about two minutes.
- `uvx prek run --all-files`: the linters and formatters.

All three pass before a change lands.

## Rules

- A lesson shows the failure before the fix, with `problem` and `fix` from `lib.sh`. They end it with exit code 1 when
  what was seen is not what was expected. Never print a claim that was not checked.
- What a lesson makes likely on purpose (a delay, a low limit) is said on its page.
- Every container is made by `create` in `pg-lab`, so that it gets the limits and the label. Removal goes by the label
  of the run, never by a name or a pattern.
- No published port, no lesson that needs the internet, nothing written outside the containers except a temporary file.
- bash 3.2 and the BSD tools of macOS: no associative arrays, no `mapfile`, no `${x^^}`.
- A new lesson needs its page with links to the PostgreSQL docs of the version in `lib.sh`, a row in the README and a
  line in the CHANGELOG. Second line of the script: `# Name: what goes wrong`, which `pg-lab list` prints.
- The PostgreSQL image is pinned by digest. After a change of it, run all the lessons; a new major version also changes
  the documentation links.
