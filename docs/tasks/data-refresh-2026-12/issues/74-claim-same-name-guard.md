# 74 — Claim refuses a same-name claim from another worktree

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

On 2026-12-10 two sessions were given the same `CLAIM_AS` (`irs-990-source`) for ticket 67. The second session's `just claim 67` printed "already claimed by you" and went ahead, and it worked in the first session's worktree for about 8 minutes before noticing. Re-claiming a ticket under your own name was a silent no-op, so a shared name (including the default `user@host`) let two sessions both hold one ticket. A worktree check wouldn't have helped, because both sessions claimed from the main checkout.

- A same-name re-claim is now refused with a message that says another session may hold the ticket. `--resume` (`just claim NN --resume`) accepts your own earlier claim.
- The agent brief says to give every session a distinct `CLAIM_AS`.

## Done when

- A same-name re-claim fails without `--resume` and succeeds with it (`test_claim_ticket`)
- `just check` passes
