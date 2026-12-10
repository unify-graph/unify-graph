# 68 — Retro 2: just land, just worktrees, GEXF export, edit-by-content note

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

From the second 2026-12-10 retro.

- **`just land`** (`scripts/land.py`). Work reached main through a hand-typed fetch/merge/push loop, 7 times in one session. It conflicted on the generated ticket table most times, twice pushed a merged tree that `just check` hadn't run on, and once fell through to `git worktree remove --force` in the middle of a merge. `land.py` does the following:
  - merges `forgejo/main` in, resolving conflicts confined to `docs/tasks/*/README.md` the documented way and aborting on any other conflict
  - runs `just check` on every new merged tree
  - pushes `HEAD:main`, merging and checking again if main moved
  - on any failure, exits 1 with the worktree as it was, and never deletes anything
- **`just worktrees [--prune]`** (`scripts/worktrees.py`). There were 65 worktrees. The report groups them as done, locked, dirty, unpushed or open. The links `just setup` creates (`.cache`, `.venv` and the names link) don't count as dirt, because older checkouts' `.gitignore` doesn't match them as symlinks. That had made 20+ finished worktrees look dirty. `--prune` runs `git worktree remove` (never `--force`) on "done" worktrees only, after a prompt or `--yes`. First report: 44 done, 9 locked, 6 dirty, 4 unpushed, 2 open. Nothing has been pruned yet.
- **GEXF export.** Every build printed "GEXF export failed: reciprocity_pct has type long but value double". GEXF takes an attribute's type from its first value, and `reciprocity_pct` mixes ints and floats. `analyze.py` now promotes such attributes to float, and an export failure now fails the build instead of printing a warning.
- **Edit by content.** `docs/agents/local-names-file.md` now says to edit names-file entries by key or hash, never by line number (the publish doc already says this for the SHA list, ticket 66).

## Done when

- `just land` passes its throwaway-repo tests: fast-forward, moved main, ticket-table conflict, other conflict aborts, failing check pushes nothing, refuses a dirty or empty HEAD
- `just worktrees` groups correctly and `--prune` removes only "done" worktrees (`test_worktrees`); both are wired into `just check` and CI as `land-test`
- The build produces GEXF and GraphML with no warning
- `just check` passes
