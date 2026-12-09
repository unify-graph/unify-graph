# 02 — Research new primary-source releases since 2026-04-25

Type: research
Status: ready-for-agent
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
  for the site, so it needs a decision before v6 data is used.
