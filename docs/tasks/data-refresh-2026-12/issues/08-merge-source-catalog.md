# 08 — Merge source catalog

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Merge branch `worktree-epstein-source-catalog` (Forgejo) into `main`. It adds SRC-012..021 to `.kb/sources.cue` and the catalog `docs/sources/README.md`, with the SRC-004 licence corrected to CC BY-NC-SA 4.0. ADR-006 sets the order: this merges before any registry work (09).

Also merge or cherry-pick the peer research note `docs/epstein-primary-sources-2026-research.md` from `worktree-agent-a0085b509e89a305f` (commit `9630b83`). `docs/sources/README.md` links to it.

Then merge `worktree-skills-setup-todo` (ADR-004..008, `GLOSSARY.md`, `spec.md`, these tickets). Tickets 09–25 depend on it.

Human because it merges to `main`.

## Done when

- All three branches merged, in that order; `docs/sources/README.md` links resolve
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Answer

Done 2026-12-09. All three branches were combined on `data/2026-12-intake-merge` (e89eed0), and Forgejo `main` was fast-forwarded to it. PR #1 was closed as superseded, and the merged branches were deleted.
