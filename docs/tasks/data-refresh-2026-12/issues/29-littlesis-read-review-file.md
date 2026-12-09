# 29 — Littlesis read review file

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`reconcile_review.cue` now has a `littlesis` section (2026-12-09 review: 9 namesake ties checked, steve_cohen corrected to 14974) and a `sec` section (ticket 23 decisions). `littlesis_enrich.py` and `sec_edgar.py` don't read their sections yet. Wire both to `reconcile_common`, the same way as `wikidata_reconcile.py`: `confirmed` wins, `rejected` is never used, `none` proposes nothing. `sec_edgar.py` should then stop needing the hand file `sec_ids_reviewed.cue`; fold it in.

## Done when

- `just check` passes
