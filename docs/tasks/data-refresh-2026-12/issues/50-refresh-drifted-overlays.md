# 50 — Refresh drifted generator outputs (DOJ mirror, OpenSanctions, LittleSis, Epstein Archive)

Type: task
Status: done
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

## Comments

### 2026-12-10 — done

- **DOJ rescan mirror:** regenerated. Registered EFTA IDs went from 289 to 410 and mirrored from 287 to 406; additions only. EFTA02756508 (cited in the House Oversight majority report) is `removed_from_origin`. Four IDs aren't in the manifest: EFTA00013505, EFTA00027289, EFTA00128289, EFTA02731862.
- **LittleSis:** 8 new IDs for entities added since the last sweep. All are unique name matches under the script's rule (ratio 1.00; Cecile deJongh 0.97), and no existing ID changed. Six are corroborated by their LittleSis relationships: larry_visoski (Position: Jeffrey Epstein, JEGE LLC), mary_erdoes (JPMorgan), stewart_oldfield (Deutsche Bank), faith_kates (Next Model Management), cecile_de_jongh, and michael_wolff (Daily Mail). **Spot-check bella_klein (388884, one donation to Giuliani) and harry_beller (460213, no notable relationships):** exact names with little to confirm they're the same people. To drop either, add a `reconcile_review.littlesis` rejection and re-run.
- **OpenSanctions:** overlay regenerated, with matches unchanged (59). Only the queue comment changed, from 5 to 10 awaiting review. The review itself is a human decision, now **ticket 52** (ready-for-human, with a first-read recommendation per entity).
- **Epstein Archive:** kept frozen, not regenerated. SRC-002 is defunct, and its registry entry says the overlay "is frozen … It is not re-ingested" (ADR-005). A re-run against the same frozen snapshot would add larry_visoski and prince_andrew and relabel jp_morgan and wexner from `fuzzy` to `alias` (same IDs) after ticket 36's matcher changes. Thawing it is a decision for whoever owns ADR-005.
- `check_counts.py --fix` found nothing to change. `just check` passes.
