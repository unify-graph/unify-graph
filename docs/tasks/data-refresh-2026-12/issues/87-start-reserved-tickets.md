# 87 — just start for tickets reserved with new-ticket

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`just start NN` (ticket 83) claimed first, and a ticket reserved with `just new-ticket` cannot be claimed until it is on `main` as ready-for-agent, so a new ticket's worktree had to be made by hand. `new-ticket` also wrote the stub into whichever checkout it ran in.

- `just start NN` starts a ticket that is not on `main` when it is reserved under your `CLAIM_AS`: the reservation stands in for the claim. It writes the stub into the new worktree and takes the branch slug from the reservation. A reservation under another name, or no reservation, is refused.
- `just start-new SLUG "Title"` reserves the next number without writing a stub (`claim_ticket.py new --no-stub`) and starts it.

## Done when

- Both paths covered by `just claim-test`
- `just check` passes

## Comments

**2026-12-10.** Done.
