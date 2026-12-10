# 60 — Claim tooling refuses to run from a stale checkout

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

From the 2026-12-10 retro. The session `mth-peaceful-walrus` ran `just claim 56` and `just claim 57` from a checkout made before ticket 53. That old copy of `claim_ticket.py` wrote `Claimed-by` lines to main and never read `forgejo/claims`, where both tickets were already claimed. Ticket 56 was done twice and 57 was half-implemented twice. The same old copy's `just claims` gave a wrong picture of what was free.

- `claim_ticket.py` compares itself with `forgejo/main:scripts/claim_ticket.py` before every command and refuses if they differ. `CLAIM_ALLOW_STALE=1` is for work on the script itself. A remote main without the file skips the check.
- A guard in the current script can't stop an older copy, so `ticket_table.py` (pre-commit through `check-fast`, and CI) also fails on a live pre-53 claim on main: `Status: claimed`, or `Claimed-by:` on a ticket that isn't finished. The leftover `Claimed-by` lines on done tickets 40, 45 and 55 are removed.

## Done when

- A stale copy of the claim script refuses every command, and a current copy runs (`test_claim_ticket`)
- A live legacy claim on main fails `ticket-table`, and a leftover line on a done ticket doesn't (`test_ticket_table`)
- `just check` passes
