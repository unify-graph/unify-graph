# 02 — Research new primary-source releases since 2026-04-25

Type: research
Status: done
Blocked by: —

## Command

```text
/research What Epstein-related primary sources were released or updated between 2026-04-25 and 2026-12-09 (DOJ EFTA data sets, House Oversight releases, unsealed grand jury transcripts, CourtListener filings, rhowardstone dataset versions)? For each: URL, format, whether it has an API or bulk download, and which of the 132 entities in people.cue/organizations.cue it likely touches.
```

## Known gaps to cover (from `.kb/sources.cue`)

- SRC-001 DOJ EFTA library — only reached via DugganUSA, no direct ingest
- SRC-004 rhowardstone — 524 entities vs. our 132; ~390 unexamined candidates
- SRC-005 House Oversight — listed, **no script, no overlay**
- SRC-006 Grand jury transcripts — listed, **no script, no overlay**
- SRC-011 CourtListener — new filings (habeas, grand jury unsealing)
- TODO.md: OpenCorporates for corporate entities still open

## Done when

A cited markdown file exists in the repo and is linked here under `## Answer`.

## Answer

[`docs/epstein-primary-sources-2026-research.md`](../../../epstein-primary-sources-2026-research.md)
(researched 2026-12-09). The full source list is in [`docs/sources/README.md`](../../../sources/README.md),
and SRC-012..021 were added to `.kb/sources.cue`.

- No new DOJ data set since 2026-04-25. New material came from House Oversight (transcripts,
  a majority report on 11-10), Senate Finance (Wyden report, 08-04), new 2026 CourtListener
  cases, rhowardstone v6 (11-22) and rhowardstone/doj-rescan (09-14).
- epsteininvestigation.org (SRC-002) was retired in late May 2026, not moved. The sweep now
  reads the Wayback capture from 2026-02-15.
- rhowardstone (SRC-004) is now CC BY-NC-SA 4.0. This conflicts with the CC BY 4.0 declared
  for the site, Decided in ADR-009: internal use is OK; publish IDs only.

Second, independent pass (same day):

Findings: [`docs/new-releases-2026-12-research.md`](../../../new-releases-2026-12-research.md) (researched 2026-12-09).

- **SRC-001 DOJ:** no new data sets since DS9–12 (2026-01-30). The index links match the 2026-04-25 capture. Per-file EFTA URLs are stable but sit behind an age-verify/Akamai gate.
- **SRC-002 epsteininvestigation.org:** retired between 2026-05-27 and 05-29. There is no successor dataset; the notice points to DOJ and Jmail. The nearest substitute is epsteinexposed `/api/v2/export/persons`.
- **SRC-003 epsteinexposed:** API v2 is anonymous at 100 req/h. CSV exports have 1,850 persons. The sweep still uses the undocumented v1.
- **SRC-004 rhowardstone:**
  - v6 (2026-11-22) re-OCRs every page.
  - **The licence is now CC BY-NC-SA 4.0** (it was public domain until at least 2026-03-20).
  - The git history was rewritten.
  - The registry had 1,614 entries back in Feb. What grew is the KG, from 524 to 606.
- **SRC-005 House Oversight:**
  - 16 transcripts (May–Nov) and the 2026-11-10 report; no new document batches.
  - The transcripts are text-native PDFs with no Bates numbers.
  - The estate batches use `HOUSE_OVERSIGHT_nnnnnn` Bates numbers with a load-file CSV (no name index).
- **SRC-006 grand juries:** nothing new in the window. The Dec 2025 unsealings sit in DOJ "Court Records" folders as EFTA PDFs, with no name index. Which files are the transcripts is uncertain.
- **SRC-011 CourtListener:** the Maxwell §2255 was denied in late Aug 2026. The v4 API returns 401 without a token, and no token is configured.

The questions left open for 03 were settled in ADR-008 and ADR-009: the NC/SA licence boundary, the frozen SRC-002 overlay, and the human-nominated candidates.
