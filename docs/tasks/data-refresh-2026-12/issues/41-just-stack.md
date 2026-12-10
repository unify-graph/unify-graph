# 41 — just stack

Type: task
Status: claimed
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Merging a branch into the integration line was the same hand sequence about 23 times on 2026-12-09: fetch, merge, `check_counts.py --fix`, `just check`, commit the figures, push, confirm the result fast-forwards from `forgejo/main`. Site figures went stale after every document merge.

Add `just stack <branch> [onto]` that does exactly that, in a temporary worktree so the caller's checkout is untouched, refuses on conflicts or a failing check (leaving the worktree for inspection), and pushes only to `forgejo`. Optionally `--main` to fast-forward `forgejo/main` when the result descends from it.

## Done when

- Tests on throwaway repos: clean merge, conflict refused, failing check refused, figure refresh committed, no push to origin
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).
