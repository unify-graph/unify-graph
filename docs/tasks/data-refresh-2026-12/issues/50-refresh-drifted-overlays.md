# 50 — Refresh drifted generator outputs (DOJ mirror, OpenSanctions, LittleSis, Epstein Archive)

Type: task
Status: claimed
Claimed-by: unify-graph-claude (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Found while verifying ticket 48 (2026-12-10): re-running each generator reproduced its header, but four bodies differ from the committed overlays because the inputs moved on.

- `doj_rescan_mirror.py` → `documents_mirror.cue`: registered EFTA 289 → 410, mirrored 287 → 406, 1 removed, 4 not in the manifest. The mirror wasn't re-run after the House Oversight and DOJ-OCR documents landed. Cache: `.cache/doj-rescan`.
- `opensanctions_reconcile.py` → `opensanctions_ids.cue`: the review queue grew from 5 to 10 candidates (matched count unchanged at 59). The new candidates need human review in `reconcile_review.cue` first (ready-for-human part).
- `littlesis_enrich.py` → `littlesis_ids.cue`: 8 changed lines; check whether they're new IDs or review-comment churn.
- `epstein_archive_sweep.py` → `epstein_archive_ids.cue`: the matcher now tags jp_morgan as `alias` rather than `fuzzy 97%` and adds one line, after ticket 36's matcher guards. The source is frozen (SRC-002, defunct), so only the matcher changed; decide whether to regenerate a frozen overlay.

Run each generator, review the diff, and commit per source with `check_counts.py --fix`. Once ticket 42 lands, the caches live in the shared cache directory.

## Done when

- Each of the four overlays regenerated (or a reason recorded for keeping it frozen)
- New OpenSanctions candidates reviewed in `reconcile_review.cue`
- `just check` passes
