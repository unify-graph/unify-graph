# 05 — Implement the tickets from 04

Type: task
Status: ready-for-human
Blocked by: 08–25 (umbrella: done when all are done)

Either per ticket, clearing context between each:

```text
/implement docs/tasks/data-refresh-2026-12/issues/<NN>-<slug>.md
/clear
```

or the whole spec in one run on an integration branch:

```text
/implement-spec
```

Every ticket ends with `cue vet ./...` and `./build.sh` passing.

## Comments

### 2026-12-09

Start with the unblocked tickets: 08 (human merge), 10, 12, 15. Ticket 25 needs `a local env file outside the repo` containing `COURTLISTENER_TOKEN=...`.
