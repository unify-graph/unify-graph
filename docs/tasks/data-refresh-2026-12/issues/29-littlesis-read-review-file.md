# 29 — Littlesis read review file

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`reconcile_review.cue` now has a `littlesis` section (2026-12-09 review: 9 namesake ties checked, steve_cohen corrected to 14974) and a `sec` section (ticket 23 decisions). `littlesis_enrich.py` and `sec_edgar.py` don't read their sections yet. Wire both to `reconcile_common`, the same way as `wikidata_reconcile.py`: `confirmed` wins, `rejected` is never used, `none` proposes nothing. `sec_edgar.py` should then stop needing the hand file `sec_ids_reviewed.cue`; fold it in.

## Done when

- `just check` passes

## Comments

### 2026-12-09 — done

Both sweeps now go through `scripts/reconcile_common.py`, as `wikidata_reconcile.py` does: `confirmed` wins, `rejected` IDs are never used, `none` means no search and no ID, an ID already in the overlay is kept, and the write is refused when an accepted ID would change or drop with no review entry. Review notes and rejections are copied into the overlays as comments.

- `littlesis_enrich.py`: rejected IDs are dropped from the search results before the shared matcher runs, so they also break namesake ties. The overlay is decided apart from the relationship fetch, so a network error no longer drops an ID. New `--no-search` (apply the review only, no network) and `--out-dir` (dry run). Paths no longer depend on the working directory, and the `Generated:` timestamp is gone, so reruns are deterministic. Rerun with `--no-search`: the same 88 IDs. Only the header and comments changed.
- `sec_edgar.py`: `HOLD` is removed because the review file now covers both of its entries. Confirmed CIKs come from `reconcile_review.sec`, and `sec_ids_reviewed.cue` is deleted, so `sec_ids.cue` is the only SEC overlay. `--dry-run` is replaced by `--out-dir`. New `--offline` reads only `.cache/sec` (Wikidata P5531 included) and needs no User-Agent. `sec_ids.cue` holds the same 20 CIKs as the old two files combined (apollo = 0001411494). The run used the cache, except for three EDGAR submissions records for confirmed CIKs (bear_stearns, cantor_fitzgerald, highbridge_capital) and the live Wikidata P5531 fetch. A second `--offline` run gave a byte-identical file.
- `reconcile_common.render_overlay` takes the external_ids field name (SEC: `sec_cik`, review section `sec`) and optional per-entity provenance comments. There are two new unit tests in `scripts/test_reconcile_common.py`.
- `just check`: 0 mismatches. `cue export -e entities | grep -c sec_cik` = 20.

### 2026-12-09 — follow-up (branch ticket/29-followups)

- **Vet checks.** `_confirmedNotInOverlay` and `_rejectedInOverlay` in `reconcile_review.cue` cover all four sections (`sec` → `sec_cik`). `cue vet` now fails when an overlay lacks a confirmed ID or carries a rejected one. This restores the guarantee the deleted `sec_ids_reviewed.cue` gave. Tested negatively: steve_cohen littlesis set to 332489, ubs sec_cik set to 0001610520.
- **Notable relationships.** `extract_notable_relationships` read `rel["type"]` and `rel["target"]`, which the normalised dicts never had, so `notable_relationships` was always empty. It now filters on LittleSis `category_id`: 1 Position, 3 Membership, 5 Donation and 10 Ownership, checked against live API data. It names the other party from the `entity`/`related` URL slugs. Three unit tests cover it.
- **Live dry run** (`--out-dir`): 88 matched, 0 errors, 85/88 with notable relationships. The overlay is byte-identical to `littlesis_ids.cue`.
- **Still open.** Only the first page of 100 relationships is fetched, so `relationship_count` is capped for 21 entities. `blockchain_capital` and `honeycomb` are still unresolved in `reconcile_review.sec`.
