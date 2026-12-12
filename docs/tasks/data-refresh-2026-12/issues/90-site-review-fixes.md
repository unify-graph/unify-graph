# 90 — Site review: fix stale views, add connection-evidence, flows, FEC and corpus views

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Filed on 2026-12-10, just before the front end and analysis sweep (`docs/tasks/frontend-analysis-sweep-2026-12/`, ported as ticket 91). The sweep did the stale views, the flows view (Money Flows), and the connection-evidence parts (Link evidence toggle, uncited links list, source coverage table on the Evidence Map). What is left is two views:

1. **FEC contributions.** `fec_documents.cue` holds one `financial_record` per person and election cycle (ticket 77): cycle, contribution count, total, first and last date, top recipients. Show them per person: cycles on a time axis, totals, top recipient committees. Publish only the allowlisted fields (`scripts/enrichment_allowlist.py`, `FEC_DOCUMENT`); never addresses, employers or occupations. Name a committee, not what giving to it implies about the person (CLAUDE.md, "Page text states what a measure is").
2. **Corpus.** A view of the document registry itself: documents by source family, `doc_type` and year, how many are DugganUSA stubs nobody has read, how many have cached text, and which entities each cites. The Evidence Map's coverage table and the timeline's documents-per-year strip cover part of this; build on them rather than duplicate them.

Both follow the site rules in CLAUDE.md (a new view needs a nav button, an entry in `VIEWS`, a branch in `switchView`, a script tag; nothing loaded from another host).

## Done when

- FEC and corpus views exist, each reachable by keyboard and by URL hash, and `site-smoke` opens them
- `check_site_data.py` and the privacy scans pass on the published data
- `just check` passes
