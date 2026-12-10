# Local names file

`.kb/candidates.local.cue` holds the candidate names, plain extraction values, counts, plain `possible_duplicate_of` entity ids (ticket 57) and the salt behind every hashed record in `.kb/candidates.cue` (ADR-009, ADR-011). It is never committed. Losing the salt would duplicate every hashed record on the next sweep, so there is exactly one copy, outside the repo, and every worktree links to it (ticket 40).

## Where it lives

| Path | What |
|------|------|
| `$UNIFY_STATE_DIR/candidates.local.cue` | The canonical file. `UNIFY_STATE_DIR` defaults to `a private directory outside the repo/`. |
| `$UNIFY_STATE_DIR/names-backups/` | Dated copies: one before every sweep write, one per `just names-backup`, and any differing worktree copy `just names-link` replaced. |
| `.kb/candidates.local.cue` | A gitignored symlink to the canonical file, made per worktree. |

Set `UNIFY_STATE_DIR` the same way for `just` and for the sweep, or they will disagree.

## Setup (once per worktree)

```bash
just names-link
just kb-vet
```

`names-link` is idempotent and prints paths only:

- With no canonical file yet, it adopts this worktree's regular copy as the canonical file.
- When a regular copy differs from the canonical one, it moves it to `names-backups/…-worktree.cue` and links. Nothing is deleted.
- When the canonical file is unreachable (no `/mnt/s`, as in CI), it removes the link and exits 0. `.kb` then vets without names, and `candidateQueue` shows hashes.

A dangling link fails `cue vet` with "no such file or directory". Run `just names-link` again.

## Sweep

`scripts/candidate_sweep.py` reads and writes the canonical file directly. It refuses to run when `.kb/candidates.local.cue` exists but does not resolve to that file, since a stale per-worktree copy is the failure this setup prevents. Before each write that changes the file, it copies the previous version to `names-backups/candidates.local.<UTC timestamp>.cue`.

## Backup and restore

```bash
just names-backup          # copies the canonical file, prints the restore command
cp "$UNIFY_STATE_DIR/names-backups/<file>.cue" "$UNIFY_STATE_DIR/candidates.local.cue"
just kb-vet                # the salt check recomputes every hash
```

Never `cat` or paste the file. It holds names that must not appear in logs, commits or tickets.

Keep the state directory private: mode 700 for directories, 600 for files (`names-link` and `names-backup` set 700 on the directories they create). The old location `/mnt/s/repos/state/unify-graph` (a Windows drive, where modes cannot be restricted) was renamed `*.MOVED-DO-NOT-USE` on 2026-12-10.

## Inspecting one record

`just candidate <key or hash prefix>` prints a record's committed fields, its sources (document IDs, and for a slug or lead only whether it is the record's own), and how its name relates to the graph's entities, without printing a withheld name. `--history` repeats that for every names-file backup and for each commit that adds or removes the key. Use it instead of reading the names file by hand: a fixed-width text window can attribute a neighbouring record's fields to this one (ticket 62). Edit an entry by its key or hash, never by line number: another session may have rewritten the file since you read it (ticket 68).
