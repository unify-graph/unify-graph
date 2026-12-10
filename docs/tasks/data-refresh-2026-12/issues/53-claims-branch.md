# 53 — Move ticket claims off main

Type: task
Status: claimed
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Every `just claim`, `just release` and `just new-ticket` pushes a commit straight to `forgejo/main`. On 2026-12-10 that broke the fast-forward of a waiting batch branch four times in one session (claims and filings for 49, 51 and 52), and each time needed a no-op merge plus a ticket-table refresh.

Move claim state off `main`:
- Claims and number reservations live on a dedicated `claims` branch (or refs under `refs/claims/`), written with the same plumbing and retry loop as today.
- `just claims` / `just claim` / `just release` / `just new-ticket` read and write that ref. `main` only moves when work lands.
- A ticket's `Status:` line on `main` is updated when its work branch lands (the ticket branch sets `Status: done`), not by the claim.
- The generated ticket table can show claims by reading the claims ref; keep `just ticket-table` deterministic for a given `main`.
- Migrate the current claims (`just claims`) without losing any.

Coordinate with the session that owns `scripts/claim_ticket.py` (ticket 38).

## Done when

- Claiming, releasing and reserving a number leave `forgejo/main` unchanged
- `just claims` lists the same claims as before the migration
- `just claim-test` covers the new ref, including two sessions racing for one ticket
- `just check` passes
