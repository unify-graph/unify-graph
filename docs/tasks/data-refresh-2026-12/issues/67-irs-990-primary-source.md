# 67 — IRS Form 990 as a primary source; ProPublica as internal lead

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

ProPublica Nonprofit Explorer (SRC-024) is useful for planning, but its Data Terms of Use forbid stand-alone republication, so its data is coming off the published site (maintainer decision 2026-12-10). The figures it serves come from IRS Form 990 filings and the IRS exempt-organisation business master file, which are public records. Decided 2026-12-10: use ProPublica only internally, as a lead, and cite the IRS filing itself for anything that enters the graph (ADR-009 lead pattern; ADR-010 facts, not expression).

Start after the change that removes `propublica_enriched.json` from the published site data has landed on main.

- **ProPublica as an internal lead.** `scripts/propublica_enrich.py` writes only to the gitignored shared cache (ticket 42), never to `site/data` or a tracked file. Document in `.kb/sources.cue` (SRC-024 role: lead, internal) and `docs/sources/README.md` how it is used: ranking which foundation and shell entities to examine, spotting gaps.
- **IRS 990 filings as a registered source.** Add a new source for the IRS's own public 990 data (find the current official distribution: e-filed returns and the exempt-organisation business master file; record URL, licence status and retrieval in `.kb/sources.cue` and `docs/sources/README.md`). Register a filing as a `#Document` keyed by EIN and tax period only when it backs something in the graph.
- **What may enter the graph, citing the IRS filing:** filed totals that support or correct existing `flows.cue` entries and foundation descriptions; grants to other organisations (Schedule I) as candidate connections or flows between existing entities. Every such item cites the registered IRS filing, never ProPublica.
- **People named in 990s** (officers, directors, trustees, key employees in Part VII): they enter only as candidates under the normal rules (two independent extractions, human review, excluded classes, hashed by default unless the source marks a public role). Do not promote anyone from a 990 alone.
- A sweep in the usual pattern (cache, offline mode, keep-existing, dry run) and tests on synthetic data. The privacy scan must stay at 0.

## Done when

- ProPublica data is used only internally and nothing derived from it is published
- At least the graph's foundation entities have their IRS 990 filings checked; any change to flows or descriptions cites a registered IRS filing
- 990-named people go through the candidate pipeline, not straight into the graph
- `just check` passes
