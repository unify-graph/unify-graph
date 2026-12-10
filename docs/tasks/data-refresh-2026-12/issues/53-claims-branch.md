# 53 — Move ticket claims off main

Type: task
Status: done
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

## Comments

**2026-12-10 (design):** claims and number reservations live on an orphan branch `claims` on forgejo (not `refs/claims/*`: the script already speaks `refs/heads/*`, and whether Forgejo accepts pushes to custom ref namespaces is unverified). One file per record: `<feature>/claims/NN` (`Ticket:` path + `Claimed-by: NAME (date; was <status>)`, or a `Released-by:` tombstone) and `<feature>/reserved/NN` (slug, title, who, date). Writes keep the old plumbing (temporary index, `commit-tree` on the fetched tip, or a root commit if the branch doesn't exist yet) and the fast-forward push with 5 retries, so two racing sessions can't both win. `check.yml` ignores pushes to `claims` (no code there to check).

- `just claim`/`release`/`claims`/`new-ticket` keep their arguments, output lines and refusal messages; the push target in the output is now `forgejo/claims`. Tickets are still read from `forgejo/main`, and `main` never moves for a claim, release or reservation.
- `Status:` on `main` is only set by work branches (`done` lands with the work). `just claims` hides claims whose ticket is `done`/`resolved`/`wontfix` on `main`, so a landed ticket drops out of the list as before.
- The ticket table shows `main` only; claims are not in it, so `just ticket-table` stays deterministic for a given `main`. Claims are listed by `just claims`.
- `just new-ticket` reserves max(numbers on `main`, numbers reserved on `claims`) + 1 on the claims branch and writes the stub (plus its table row) into the caller's working tree; it lands with the ticket's first branch. Unused reservations leave gaps.
- Legacy claims (`Status: claimed` + `Claimed-by:` on `main`) still count while the claims branch has no record for the ticket; once a record exists it wins. Releasing a legacy claim writes a `Released-by:` tombstone. So migration order doesn't matter and nothing is lost if an old-script session claims during the switch.
- Tests: 34 in `scripts/test_claim_ticket.py` (the original 18 adapted to the claims branch, plus deterministic races for one ticket, for the next number and for the branch's first commit, a real two-process race, legacy claims, and migration).

**2026-12-10 (migration, for the maintainer):** after this branch lands on `forgejo/main`, from an up-to-date checkout of `main`:

```
just claims > /tmp/claims-before.txt
just claims-migrate            # dry run: lists what it would copy
just claims-migrate --apply    # pushes one commit to forgejo/claims, then re-reads it to check every record
just claims > /tmp/claims-after.txt && diff /tmp/claims-before.txt /tmp/claims-after.txt   # expect no output
```

Dry run against forgejo on 2026-12-10 (read-only): 4 claims to copy (52, 53, 54, 55); 40, 45 and 51 carry `Claimed-by:` lines but are `done`, so they aren't claims. `just claims` from the new script printed the same lines as the old one. Re-running `--apply` is a no-op. Optional cleanup afterwards: `just claims-migrate --strip-local` rewrites the copied legacy lines in the working tree back to their `was` status; commit that on a branch with `just ticket-table --fix`. Not run against forgejo here.

Old-script window: a worktree made before this lands still runs the old `scripts/claim_ticket.py`, which writes claims and new stubs to `main` and never reads `claims`. Its `just claim` can write a legacy line on a ticket the claims branch already gives to someone else (the record wins, so that session wrongly thinks it holds the ticket), and its `just new-ticket` can reuse a number that is reserved but not landed (two `NN-*.md` files; `just claim NN` then reports them as ambiguous). After this lands, rebase or recreate worktrees before using `claim`/`new-ticket`.
