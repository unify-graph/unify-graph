# 41 — just stack

Type: task
Status: done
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

**2026-12-10:** done. `scripts/stack.py`, run as `just stack BRANCH [ONTO] [--dry-run] [--main] [--keep]`. Tests are in `scripts/test_stack.py` (`just stack-test`: 18 tests, about 5 s, part of `just check` and Forgejo CI).
- ONTO defaults to `integration/<UTC date>` and may not be `main`. The merge runs in a detached worktree under the system temp dir.
- If ONTO lacks `forgejo/main` (claims land there all day), main is merged in first.
- Conflicts are resolved only in generated files. Figure files (`README.md`, `site/*.html`) qualify when every hunk differs only in digits. Ticket-table READMEs (`docs/tasks/*/README.md`, ticket 44) qualify when the two sides match outside the table markers. The integration side is kept and the refresh step regenerates it.
- After merging, it runs `check_counts.py --fix` and `ticket_table.py --fix` and commits any change as one refresh commit. So a ticket branch that only changed its `Status:` line arrives with a fresh table.
- Then `just check`, a non-forced push to `forgejo` only (refused if that remote's URL mentions GitHub), an ancestry check against `forgejo/main`, and the one-line fast-forward command.
- `--main` pushes the result to `forgejo/main` (fast-forward only). It has been exercised only on throwaway repos.
- Branches that are already merged are a no-op.

Dry runs against real branches: `data/2026-12-batch1` and `ticket/18-promotions` report "already in forgejo/main". `chore/cue-v0.18.0` reports a refusal listing 15 conflicted files.

A full run on a local mirror merged `data/2026-12-batch8`. The full `just check` refused it on its stale ticket table (this was before table regeneration was added). With a reduced check, the run pushed it. Rerun with the default fix and check commands, it regenerated that table, passed the full `just check` and pushed to the mirror. The temp worktree has no `.venv`, so `build.sh` skips the NetworkX outputs there.

The ticket table row for 41 in `../README.md` is left for the integration merge to regenerate.
