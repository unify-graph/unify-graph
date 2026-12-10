# 05 — Implement the tickets from 04

Type: task
Status: done
Blocked by: 08, 09, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25

Umbrella: done when every ticket it lists is done.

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

**2026-12-09:** all blockers done (18 closed with 6 candidates deliberately left pending). Done.
