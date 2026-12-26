---
name: pg-lab
description:
  Show a PostgreSQL failure and its fix in a throwaway Docker database. Use when someone asks why a table
  grows although VACUUM runs, why two users got the same last item, why the server refuses connections, whether
  synchronous_commit = off is safe, why a replica does not show a fresh write, why an UPDATE under row-level security changes no rows, what "cached plan must not change result type" means, or why a migration blocks readers.
license: MIT
---

# pg-lab

In a clone of the pg-lab repository, with Docker running:

```bash
./pg-lab list
./pg-lab run 2
```

| Question                                            | Lesson |
| --------------------------------------------------- | ------ |
| A table grows, VACUUM does not help                 | 1      |
| Two users got the last item                         | 2      |
| The server has too many connections                 | 3      |
| Confirmed data is gone after a crash                | 4      |
| The replica does not show what was saved            | 5      |
| An UPDATE changes no rows, row-level security is on | 6      |
| cached plan must not change result type             | 7      |
| A migration blocks every reader                     | 8      |

- Lines with `PROBLEM:` show the failure, lines with `FIX:` the fix. Quote them; the page `lessons/N-name.md` explains
  them and links to the PostgreSQL docs.
- Exit 0: both were seen. Exit 1: one was not, or Docker failed; report the last line and do not say that the lesson
  worked. Exit 2: wrong usage.
- The output is text for people; there is no JSON.
- `--keep` leaves the database running. Remove it afterwards with the `down` command it prints.
- It is a demonstration on its own data. It does not look at the user's database and proves nothing about it.
