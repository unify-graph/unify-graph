# 40 — One canonical local names file

Type: task
Status: claimed
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`.kb/candidates.local.cue` (gitignored: names, plain values, salt) exists in a different version in every worktree. After ticket 18 and the DOJ-OCR merge, stale copies broke `.kb` vet and the merge needed a hand copy; losing the salt would duplicate every hashed record.

Keep one canonical copy outside the repo (e.g. under `a private directory outside the repo`), found through a setting with a documented default. The sweep reads and writes only there; `.kb` reads it through a symlink or a generated include that `just` sets up per worktree. Add a dated backup on every sweep write and a `just names-backup` restore note. Document it in `docs/agents/` and point to it from CLAUDE.md in one line.

## Done when

- A fresh worktree passes `.kb` vet after one `just` setup command, without copying files by hand
- A sweep run updates the canonical copy and leaves a backup
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).
