# 05 — Implement the tickets from 04

Type: task
Status: needs-triage
Blocked by: 04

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
