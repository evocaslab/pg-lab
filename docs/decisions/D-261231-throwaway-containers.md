---
id: D-261231-throwaway-containers
status: accepted # proposed | accepted | rejected | deprecated | superseded
date: 2026-12-31
reopen_when: a lesson needs more than a primary and one replica
---

# Containers are made by the runner itself and removed by label

## Context

A lesson runs a real PostgreSQL on the learner's machine, where other containers may be running. This note records the
design the runner already has.

## Drivers

- Nothing but what a run created may be removed, also after an error or Ctrl-C.
- Every container has the same memory, CPU and process limits, and no published port.
- Bash and the `docker` CLI are the only requirements.

## Considered options

| Option                                         | Fits the drivers                                  | Cost                      | Hard to undo | Evidence               |
| ---------------------------------------------- | ------------------------------------------------- | ------------------------- | ------------ | ---------------------- |
| **`create` and `start`, a run label** (chosen) | one function sets the limits, cleanup by label    | the runner holds the code | no           | `pg-lab`, `create`     |
| `docker run --rm`                              | a kill of the runner leaves no handle for the set | less code                 | no           | review only, not tried |
| Docker Compose                                 | limits and cleanup are possible                   | one more requirement      | no           | review only, not tried |

## Decision

In the context of throwaway labs on a personal machine, facing other containers that must not be touched, we chose one
`create` function and removal by a run label over `docker run --rm` and Compose, to keep the limits and the cleanup in
one place, accepting that the runner has to remove what it made.

## Consequences

- Good: `pg-lab down <run>` also removes a lab that was left behind.
- Bad: after a `kill -9` or a reboot the containers stay until `down`.

## Confirmation

`tests/test.sh`: no published port, only what carries the run's label is removed, the limits are set.
