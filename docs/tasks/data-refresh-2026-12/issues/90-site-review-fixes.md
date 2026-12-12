# 90 — Site review: fix stale views, add connection-evidence, flows, FEC and corpus views

Type: task
Status: done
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

## Comments

### 2026-12-12

Built the two remaining views; both are in the nav, in `VIEWS` and in `switchView`, open from `#view=fec` and `#view=corpus`, and are drawn from the existing `documents.json` with no new export.

- **FEC Contributions** (`site/js/view-fec.js`): reads each FEC document's published description (count, total, committee count, named recipient committees and the "other committees" sum) and its ID (cycle, contributor). One row per person, one column per election cycle, circle area by the cycle's total; a table per person (cycles, contributions, total, top named recipient committees across cycles), and a by-cycle table with every named committee and any other entity the document cites. Page text says a figure is a contribution recorded to a named committee and not a statement about why or about the person, and that cross-cycle committee totals cover the named top ten per cycle only. Descriptions that do not parse are counted and listed on the page, not dropped; currently none (committee names that contain "; " are handled). Every parsed record's recipients sum to its total and match its committee count.
- **Corpus** (`site/js/view-corpus.js`): every registered document, by source family (the Evidence Map's `sourceFamily`) and `doc_type`, with DugganUSA stubs (registered from a DugganUSA citation, not yet reviewed), dated documents (the timeline's documents-per-year strip, reused), documents citing no entity, and a filterable list of documents with the entities each cites. The Evidence Map's document-to-entity index is now a shared helper (`documentCitations`), and the timeline's year rule is `docYear`, so both pages count alike. Cached text is not counted: whether a document's text is cached is not in the published data, and the page says so.

No new site data file and no new published field, so the allowlists, `check_site_data.py` and dataset markup are unchanged. Figures are computed in the page, not written into the HTML, so `check_counts.py` has nothing new to check. `site-smoke` already opens every nav view and checks its hash; it opens both. Checked keyboard access (rows and selects reachable; Enter on a source-family row filters the list) and a narrow screen (charts and wide tables scroll sideways). `just check` passes.
