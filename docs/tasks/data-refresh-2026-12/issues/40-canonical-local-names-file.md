# 40 — One canonical local names file

Type: task
Status: done
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`.kb/candidates.local.cue` (gitignored: names, plain values, salt) exists in a different version in every worktree. After ticket 18 and the DOJ-OCR merge, stale copies broke `.kb` vet and the merge needed a hand copy; losing the salt would duplicate every hashed record.

Keep one canonical copy outside the repo (e.g. under `a private directory outside the repo/`), found through a setting with a documented default. The sweep reads and writes only there; `.kb` reads it through a symlink or a generated include that `just` sets up per worktree. Add a dated backup on every sweep write and a `just names-backup` restore note. Document it in `docs/agents/` and point to it from CLAUDE.md in one line.

## Done when

- A fresh worktree passes `.kb` vet after one `just` setup command, without copying files by hand
- A sweep run updates the canonical copy and leaves a backup
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).

**2026-12-10:** done. Canonical file: `$UNIFY_STATE_DIR/candidates.local.cue` (default `a private directory outside the repo/`), backups in `names-backups/` beside it. `just names-link` links `.kb/candidates.local.cue` to it per worktree (adopts the first copy if none exists; moves a differing copy to `names-backups/` and links); `just names-backup` copies it and prints the restore command. `scripts/candidate_sweep.py` reads/writes only the canonical path, refuses when `.kb`'s file is not a link to it, and backs up before every changing write. Path handling only; matching code untouched (ticket 36). Docs: `docs/agents/local-names-file.md`, one line in CLAUDE.md.

Seeded the canonical copy from the newest worktree copy whose hashed keys match main exactly (all copies share one salt). The other distinct versions are kept as `names-backups/*-seed-<sha12>.cue`; one holds 13 hashed entries main lacks (stale or unmerged ticket-30 work, not checked).

Verified: `.kb` vet passes with the link, without it, and fails on a corrupted salt and on a dangling link (re-run `names-link`). The sweep's write + backup and the stale-copy guard were tested on a synthetic state dir; a real sweep was not run (ticket 36 owns the next one). `/mnt/s` is drvfs, so the file is mode 777 there.
