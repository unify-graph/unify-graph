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
