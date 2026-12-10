# 44 — Generated ticket table

Type: task
Status: done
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

**2026-12-10 — done.**

- `scripts/ticket_table.py` builds the table in `docs/tasks/<feature>/README.md` between two marker comments, from each ticket's `# NN — Title` heading and its `Type:`, `Status:` and `Blocked by:` lines. `just ticket-table` fails on a stale table; `just ticket-table --fix` rewrites it. It runs in `just check` and `just check-fast` (pre-commit). READMEs without the markers are left alone.
- `just claim` and `just release` commit straight to `forgejo/main`, so they now refresh the table in the same commit (`with_table` in `claim_ticket.py`); otherwise every claim would leave main failing `just check`.
- The first generated table corrected 7 stale rows (05, 06, 18, 27, 30, 31 were done or moved on; titles now follow the headings) and added the missing tickets 33–47.
- Tests: `scripts/test_ticket_table.py` (render, escaping, markers, the stale/--fix CLI, a status edit without regenerating fails) and two new cases in `test_claim_ticket.py` (the claim/release commit carries the refreshed README; a README without markers is untouched).
- Known gaps: a session running `just claim` from a checkout older than this merge uses the old script, which leaves the table stale; the next `just check` names it and `--fix` repairs it. Two branches that both change statuses conflict inside the table; take either side and run `--fix` (written in `docs/agents/issue-tracker.md`).
