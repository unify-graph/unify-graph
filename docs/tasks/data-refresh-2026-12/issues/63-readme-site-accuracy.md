# 63 — README and site copy accuracy pass

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Rewrite README.md and the public site's copy (site/*.html: intro, view descriptions, captions, about/method text) so every statement matches the data, the registered sources and the ADRs after the December 2026 refresh. Figures stay in the forms `scripts/check_counts.py` verifies. Remove stale claims (old counts, the dropped size target, removed features, old deployment notes, open-ticket references).

## Done when

- README and site copy match the data, sources and ADRs as of 2026-12-10.
- `python3 -I scripts/check_counts.py` passes, the privacy scan reports 0, and `just check` passes.

## Comments

- 2026-12-10: Beyond copy, two small supporting changes keep the new one-way figure checked: `scripts/check_counts.py` gains the `one_way` metric (`report.summary.unidirectional_connections`) and rule, and `renderDataCounts()` in `site/index.html` fills `data-count="one_way"`.
- Left for follow-up: ProPublica enrichment is published but not registered in `.kb/sources.cue` / `docs/sources/README.md`; `docs/sources/README.md` still says SRC-007/022 await a ticket 26 decision (ADR-010 decided them); `.kb/sources.cue` descriptions quote 135-entity-era counts; `candidate_sweep.py` uses only House Oversight and Senate Finance text for document corroboration, while ADR-011 also names CourtListener filings and grand jury transcripts; `site/data/graph.gexf` builds as 0 bytes.
