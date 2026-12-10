# 38 — Claim step

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

On 2026-12-09 two sessions worked the same ticket twice (17/24 in the morning, 35 in the evening), because a ticket's `Status:` only changed when the work was merged. Add a claim that every session sees before it starts.

- `scripts/claim_ticket.py claim NN` reads the ticket from `forgejo/main` (never the local checkout), refuses unless it is `ready-for-agent`/`ready-for-human`, and pushes a one-file commit to `forgejo/main` setting `Status: claimed` and `Claimed-by: NAME (date; was <previous>)`. The working tree and index are not touched (plumbing commit on the fetched tip, fast-forward push, retried if the remote moves). Re-claiming your own claim is a no-op; someone else's claim is refused with who and since when.
- `release NN` restores the previous status; only the claimant can release. `status` lists claims.
- `just claim NN`, `just release NN`, `just claims`; `just claim-test` in `check` and CI.
- Documented in `docs/agents/issue-tracker.md`, `docs/agents/triage-labels.md` and CLAUDE.md.

## Done when

- Tests on throwaway repos cover: claim, second claimant refused, idempotent re-claim, done/untriaged/unknown refused, stale local clone still refused, working tree untouched, unrelated remote change, release, release by another refused, status listing
- `just check` passes

## Comments

**2026-12-09:** built test-first; 12 tests in `scripts/test_claim_ticket.py`.
