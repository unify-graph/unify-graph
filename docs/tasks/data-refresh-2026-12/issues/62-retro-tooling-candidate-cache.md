# 62 — Retro tooling: candidate inspector, unlinked cache report, sweep privacy note

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

From the 2026-12-10 retro (the session that double-claimed 56 and 57; see ticket 60).

- **Candidate inspector.** To check ticket 57, both sessions wrote about 10 one-off scripts each to see one hashed record's sources. One of them read a fixed text window past the record, took the next record's slug, and reported a slug mix-up that didn't exist. `just candidate <key or hash prefix> [--history]` (`scripts/candidate_inspect.py`) parses records properly and shows sources with no name: for a slug or lead it shows only whether the slug is the record's own. It also shows how the record relates to the graph's entities (exact, near, or none). `--history` covers every names-file backup and each commit that adds or removes the key.
- **Unlinked caches.** After ticket 42 the shared root held only `sec` and `doj-rescan`. The other caches lived in about 20 unlinked worktrees, several holding the only copy, so a sweep in a fresh worktree had to borrow another session's `.cache`. `just cache-status` now lists those worktrees, what each holds, and which caches exist only there.
- **Sweep privacy note.** Ticket 57's change hashed 7 names for the first time. Three of them already appear in tracked ticket notes, which only `just check` caught at the end. The `candidate_sweep.py` docstring now says to run `just privacy-check` after intake or dedup changes.

## Done when

- `just candidate` resolves a key or hash prefix and prints no withheld name (`test_candidate_inspect`, wired into `just check` and CI as `candidate-test`)
- `just cache-status` lists unlinked worktree caches (`test_cache`)
- `just check` passes
