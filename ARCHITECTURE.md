# Architecture

pg-lab is bash and the Docker command line. It has no service, no build and no stored state.

Reviewed against the code on 2026-12-26.

## Context and containers

```mermaid
flowchart LR
    accTitle: One run of pg-lab
    accDescr: A learner starts the runner, which creates a private network with a primary and, for lesson 5, a replica. The lesson talks to them through docker exec.
    learner[Learner] --> runner[pg-lab]
    runner -->|creates and removes| net
    runner -->|starts| lesson[lessons/N-name.sh]
    subgraph net[Docker network of this run, no way out]
        primary[(Primary)] -->|WAL, 5 s late| replica[(Replica, lesson 5 only)]
    end
    lesson -->|docker exec psql| net
```

## Files

| File                | Holds                                                                      |
| ------------------- | -------------------------------------------------------------------------- |
| `pg-lab`            | the commands, the container limits, start-up and clean-up                  |
| `lib.sh`            | the image, the names of a run, `sql`, `value`, `problem` and `fix`         |
| `lessons/N-name.sh` | one lesson; `# Needs: replica` in it asks the runner for the second server |
| `lessons/N-name.md` | its page                                                                   |
| `tests/test.sh`     | the runner and lesson 5 against a fake `docker`                            |

## What always holds

- Every run has a random id. Its containers and its network carry the label `pg-lab.run=<id>`, and removal asks Docker
  for that label. Nothing is found by name.
- Containers are created only in `create`, which sets the limits. Clean-up runs on every exit, unless `--keep` was given.
- `problem` and `fix` compare what was seen with what was expected, and a mismatch ends the lesson with exit code 1.
