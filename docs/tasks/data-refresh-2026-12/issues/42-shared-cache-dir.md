# 42 — Shared cache directory

Type: task
Status: claimed
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Sweep caches (`.cache/oversight` PDFs and text, `exposed`, `senate-finance`, `rhowardstone`, `duggan-names`, `doj-ocr`) live per worktree. On 2026-12-09 several steps went into finding and copying them, and the 0.63 GB DOJ text exists twice.

Read the cache root from a setting (default `~/.cache/unify-graph`) in every script that uses `.cache/`, keep `.cache/` as a fallback symlink for compatibility, and add `just cache-status` listing each cache with size, date and pin check.

## Done when

- Every sweep reads the shared root; two worktrees share one copy
- `just cache-status` lists the caches
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).
