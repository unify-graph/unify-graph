# 44 — Generated ticket table

Type: task
Status: claimed
Claimed-by: unify-graph-claude (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Ticket status lives in two places: each ticket's `Status:` line and the feature README table. On 2026-12-09 the README still showed 27, 30 and 31 open after they were done.

Generate the table in `docs/tasks/data-refresh-2026-12/README.md` (between markers) from the ticket files: number, title, status, blocked-by. Add a check to `just check` that fails when the table is stale, and a `--fix` mode.

## Done when

- The table matches the ticket files; editing a Status line without regenerating fails the check
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).
