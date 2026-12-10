# 80 — Publish rewrite strips ProPublica data from history

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`scripts/propublica_enriched.json` (ProPublica Nonprofit Explorer data, SRC-024, internal only) was committed once and removed later. Its blobs are still in the history that `just publish-github` rewrites, and the rewrite only drops outreach drafts, so the published history would carry ProPublica data that its Data Terms of Use forbid redistributing (ticket 67).

- `just publish-github` drops `scripts/propublica_enriched.json` and `site/data/propublica_enriched.json` from every commit.
- `scripts/publish_verify.sh` (run by `publish-github` and the GitHub pre-push hook) refuses a history in which any commit touches either path.

## Done when

- The rewrite removes both paths, and the verify step refuses a history that still has them
- `just hooks-test` covers both
- `just check` passes

## Comments

**2026-12-10.** Done as above. The current GitHub mirror predates the change and still holds the file in its history; it is cleared the next time the mirror is rewritten and force-pushed with `just publish-github`, which this ticket does not do. GitHub keeps unreachable objects reachable by SHA after a force-push, so before the repository goes public the old objects also need a purge or a fresh repository.
