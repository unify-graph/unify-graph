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
