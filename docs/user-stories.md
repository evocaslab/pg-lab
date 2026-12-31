# User stories

What a person reaches with pg-lab and what confirms it. The status is `partial` where the proof is a shell test or a
real run, which `dossier check` cannot look up by name.

## Index

| Id   | Goal                                   | Actor     | Status  |
| ---- | -------------------------------------- | --------- | ------- |
| US-1 | see a PostgreSQL failure and its fix   | developer | partial |
| US-2 | look around in the database afterwards | developer | partial |
| US-3 | try it without a trace on the machine  | developer | partial |
| US-4 | run every lesson with one command      | developer | partial |

## US-1: see a PostgreSQL failure and its fix

```yaml
schema: 1
id: US-1
actor: developer
goal: see a PostgreSQL failure and its fix
why: so that I know the failure when I meet it in production
status: partial
accept:
  - gwt: Given Docker, when I run a lesson, then it shows the failure, then the fix, and exits 0.
    test: a lesson that shows the failure and the fix exits 0
  - gwt: Given a server on which the failure does not appear, when I run a lesson, then it says so and exits 1.
    test: "the failure does not appear: exit 1"
proof:
  cmd: ./pg-lab run all
```

## US-2: look around in the database afterwards

```yaml
schema: 1
id: US-2
actor: developer
goal: look around in the database afterwards
why: so that I can try my own queries on it
status: partial
accept:
  - gwt: Given a lesson, when I run it with --keep, then the database stays and I get the command that removes it.
    test: --keep says how to remove the lab
proof:
  cmd: tests/test.sh
```

## US-3: try it without a trace on the machine

```yaml
schema: 1
id: US-3
actor: developer
goal: try it without a trace on the machine
why: so that my other containers and my work are safe
status: partial
accept:
  - gwt: Given other containers, when a lesson ends or fails, then only what this run created is removed.
    test: only what carries the label of this run is removed
  - gwt: Given any lesson, when its containers start, then each has memory, CPU and process limits.
    test: both containers have memory, CPU and process limits
proof:
  cmd: tests/test.sh
```

## US-4: run every lesson with one command

```yaml
schema: 1
id: US-4
actor: developer
goal: run every lesson with one command
why: so that I can watch or verify the whole set at once
status: partial
accept:
  - gwt: Given Docker, when I run all lessons and one fails, then the rest still run.
    test: "run all, some lessons fail: it names them and still runs the last one"
  - gwt: Given a lesson that failed, when run all ends, then it names it and exits 1.
    test: "run all, some lessons fail: exit 1"
proof:
  cmd: ./pg-lab run all
```
