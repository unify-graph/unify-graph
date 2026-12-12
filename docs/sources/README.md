# Source catalog

**Updated:** 2026-12-12

Every external source unify-graph uses or is considering. The typed registry is
[`.kb/sources.cue`](../../.kb/sources.cue): each row's `SRC-` id points to its entry there.
Add a source to both places.

Findings on what changed between 2026-04-25 and 2026-12-09 go in
[`docs/epstein-primary-sources-2026-research.md`](../epstein-primary-sources-2026-research.md).

New sources the note found are now covered: the Oversight majority report (2026-11-10)
under SRC-005, rhowardstone v6 (SQLite, 2026-11-22) under SRC-004 as a lead only, the
rhowardstone/doj-rescan hash manifest (2026-09-14) as SRC-022, and the new 2026 cases
(Phang v. Blanche, New Mexico v. DOJ, Doe v. FirstBank Puerto Rico, Black v. House
Oversight) under SRC-011 (ADR-008).

Each registry entry also records its `role` (`id_overlay`, `evidence`, `candidate_feed`,
`mirror`, `extraction`, `lead`), `status` (`active` or `defunct`), `licence`, and an `attribution` line where
one is owed (ADR-005, ADR-006, ADR-009). The licences of SRC-002, 007, 008, 009, 011, 020
and 022 were checked on 2026-12-09, and SRC-024's on 2026-12-10; the citations are in
[`docs/source-licences-2026-12-research.md`](../source-licences-2026-12-research.md).

## Already integrated

| SRC | Source | Entry point | Format | Access | Repo hooks |
|---|---|---|---|---|---|
| 001 | DOJ Epstein Files Transparency Act data sets | https://www.justice.gov/epstein/doj-disclosures | PDF / OCR | Bulk download by data set | `documents.cue` |
| 002 | epsteininvestigation.org entity export | https://www.epsteininvestigation.org/api/download/entities | CSV | **Retired** in late May 2026, not moved. All API paths return a 308 redirect to `/`. The last copy is a Wayback capture from 2026-02-15 (`20260215114518id_`), which the sweep now reads. **Licence:** none named; its own terms allowed use for research, journalism or any lawful purpose with attribution, so the frozen IDs stay, credited | `scripts/epstein_archive_sweep.py`, `epstein_archive_ids.cue` |
| 003 | Epstein Exposed | https://epsteinexposed.com/api/v2/export/persons | CSV | anonymous export (100 req/h) | none |
| 004 | rhowardstone/Epstein-research-data | https://github.com/rhowardstone/Epstein-research-data | CSV, SQLite (v6) | Git clone / raw files / releases. **Licence: CC BY-NC-SA 4.0**, no longer public domain. **Internal use OK; publish IDs only** (ADR-009): v6 is a lead, and published facts need a non-NC extraction or a primary document | `scripts/rhowardstone_merge.py`, `rhowardstone_ids.cue` |
| 005 | House Oversight Committee releases | https://oversight.house.gov/ | PDF | Per-release downloads | none |
| 006 | Unsealed grand jury transcripts: SDNY 2019, Maxwell 2020, FL 2005/2007 | various courts | PDF | Per-document | none |
| 007 | DugganUSA EFTA API | https://analytics.dugganusa.com/api/v1/search | JSON | API. **No open licence:** only draft terms exist and they bar passing the data on. Published on a facts-only basis (ADR-010): EFTA IDs (DOJ's own), which DOJ document mentions which entity, and a document-type label, attributed "citations found via DugganUSA"; never DugganUSA text. `totalHits` (the mention count) is not capped at 1,000: cached responses report up to 16,421; responses returned 20 rows in `hits` when 25 were requested (ticket 101) | `duggan_evidence.cue` |
| 008 | OpenSanctions (self-hosted yente) | local yente stack | JSON | API. **CC BY-NC 4.0** data: internal use OK; publish IDs only (ADR-009) | `opensanctions_ids.cue` |
| 009 | LittleSis | littlesis.org API | JSON | API. **CC BY-SA 4.0**: publish bare IDs only, since properties would trigger ShareAlike | `scripts/littlesis_enrich.py`, `littlesis_ids.cue` |
| 010 | Wikidata | SPARQL endpoint | JSON | API | `scripts/wikidata_*.py`, `wikidata_bio.cue` |
| 011 | CourtListener | https://www.courtlistener.com/api/rest/v4/ | JSON | REST API (token). Court records are public domain; bulk data is under the **Public Domain Mark 1.0**. The ToS bar FCRA-type uses | `courtlistener_ids.cue` |
| 023 | kabasshouse/epstein-data DOJ OCR (Hugging Face) | https://huggingface.co/datasets/kabasshouse/epstein-data (pinned commit `bd952b38`) | Parquet (zstd) | Bulk download of the 15 `data/documents` files, about 0.63 GB. **CC BY 4.0**; DataSet 9 rows are rhowardstone Tesseract text (may be NC). **Internal only; publish EFTA IDs only** (ADR-013). Role `extraction`: corroborates candidates (`doc:doj_ocr`), Gemini non-photo rows only. `recovered_redactions` is never fetched | `scripts/doj_ocr_fetch.py`, `scripts/candidate_sweep.py --doj-ocr` |
| 024 | ProPublica Nonprofit Explorer | https://projects.propublica.org/nonprofits/api | JSON | API v2, anonymous. **ProPublica Data Terms of Use** (https://projects.propublica.org/datastore/terms/), not an open licence: cite ProPublica; no stand-alone redistribution, sub-licensing or resale. Role `lead`, internal only (maintainer decision 2026-12-10, ticket 67): EINs plus 990 summary figures for the graph's foundations, kept in the shared cache (`$UNIFY_CACHE_DIR/propublica/`), never in `site/data` or a tracked file. Used to rank which foundation and shell entities to examine and to spot gaps (a foundation with no IRS-confirmed EIN); `scripts/irs990_sweep.py` checks its EINs against the IRS's own records, and the graph cites the IRS filing (SRC-025), never ProPublica. The site links to each foundation's Nonprofit Explorer page by EIN | `scripts/propublica_enrich.py` (writes the shared cache only) |
| 025 | IRS Form 990 Series Downloads and EO Business Master File | https://www.irs.gov/charities-non-profits/form-990-series-downloads, https://www.irs.gov/charities-non-profits/exempt-organizations-business-master-file-extract-eo-bmf | XML in ZIP, CSV | Yearly index CSVs (2019 on, tax years 2018 on) and monthly batch ZIPs of 0.2-2.6 GB; the sweep range-reads only the returns it needs. Pre-2018 returns are in no current IRS bulk distribution; copies from the IRS's Tax Exempt Organization Search (TEOS) may be registered by hand, never by script (TEOS refuses automated clients, ticket 81). **Public disclosure records (IRC §6104)**; IRS-compiled files are US government works (17 USC 105). Return content is filer-authored: figures, EINs, tax periods, grant amounts and recipient organisations are published as facts; narrative (mission, Schedule O) is never copied beyond a brief quote (ADR-010). A return is registered (`IRS990-<EIN>-<YYYYMM>`, `financial_record`) only when it backs something in the graph: the filer's evidence and EIN, a grant flow or connection to an existing organisation, or an officer who is an existing person (connections at confidence low). People named in returns enter only as hashed candidates (`doc:irs_990`). Published summary (ticket 78): `site/data/irs990_summary.json`, per foundation and tax year, filed totals, grants to graph entities by entity ID and the document ID; allowlisted keys only, no person named | `scripts/irs990_sweep.py`, `irs990_documents.cue`, `scripts/irs990_summary.json`; `scripts/candidate_sweep.py` |
| 026 | Federal Election Commission bulk data (contributions by individuals) | https://www.fec.gov/data/browse-data/?tab=bulk-data | Pipe-delimited text in ZIP, per two-year cycle | Bulk download, no key (the OpenFEC API's `DEMO_KEY` is too rate-limited for a sweep). **Public domain** (US government work); 52 U.S.C. 30111(a)(4) bars selling or using contributor data for soliciting or commercial purposes. Roles `evidence` and `id_overlay`: per person and election cycle, a `financial_record` document with count, total, first and last date, top recipients with amounts, FEC filing and record IDs; candidate IDs on Politician entities. Contributor addresses, cities, ZIP codes, employers and occupations are never published. Conservative matching; the rest goes to `docs/sources/fec-review.tsv`. Maintainer decisions (row groups accepted or rejected, keyed by a hash; hand-checked candidate IDs) are in `fec_review.cue` | `scripts/fec_sweep.py`, `fec_documents.cue`, `fec_ids.cue` |
| 028 | UK Companies House Free Company Data Product | https://download.companieshouse.gov.uk/en_output.html | CSV in ZIP (about 0.5 GB, 2.8 GB unzipped) | Monthly snapshot of live companies only, no key; dissolved companies are not in it. **Open Government Licence v3.0**; attribution "Contains public sector information licensed under the Open Government Licence v3.0 — Companies House". Roles `evidence` and `id_overlay`: a company number (`external_ids.uk_company`) only when Wikidata P2622 lists it and the current company name equals the entity name after normalisation (legal form, and a trailing HOLDINGS or GROUP, stripped); one `registry_record` document per matched company (`UKCH-<number>`). The rest goes to `docs/sources/companies-house-review.tsv`. Registered office addresses are never written. Officer appointments need the REST API and a key: deferred until the maintainer supplies one; officers' personal details are on the site-data guard's forbidden list | `scripts/companies_house_sweep.py`, `companies_house_ids.cue`, `companies_house_documents.cue` |
| 027 | GLEIF Legal Entity Identifiers and parent relationships | https://api.gleif.org/api/v1 | JSON | API, no key. **CC0**; attribution GLEIF. LEIs on organisations by identifier route only (Wikidata P1278, SEC CIK); name-only matches go to `docs/sources/gleif-review.tsv`. Parent links only between existing entities. Identifiers and relationship facts only | `scripts/gleif_sweep.py`, `gleif_ids.cue`, `gleif_documents.cue` |
| 029 | Natural Earth 1:110m land, as TopoJSON from world-atlas 2.0.2 | `site/vendor/land-110m.json` (copied unmodified from the npm package) | TopoJSON | Vendored file, no sweep. Natural Earth data is **public domain** (naturalearthdata.com terms, checked 2026-12-12); suggested credit "Made with Natural Earth". The world-atlas packaging is ISC. Role `display`: the Geo Map draws its land outline from it; it adds no entity, ID or citation. The vendored d3 and topojson libraries are code, not data, and are not registered (`site/vendor/README.md`) | `site/js/view-map.js` |
| 024 | ProPublica Nonprofit Explorer | https://projects.propublica.org/nonprofits/api | JSON | API v2, anonymous. **ProPublica Data Terms of Use** (https://projects.propublica.org/datastore/terms/), not an open licence: cite ProPublica; no stand-alone redistribution, sub-licensing or resale. Figures come from IRS Form 990 filings. Role `id_overlay`, internal enrichment; not published (maintainer decision 2026-12-10): EINs plus 990 summary figures for 4 foundations, kept in the gitignored `scripts/propublica_enriched.json` and never copied to `site/data`. The site links to each foundation's Nonprofit Explorer page by EIN | `scripts/propublica_enrich.py` (writes the gitignored `scripts/propublica_enriched.json`) |

The [research note](../epstein-primary-sources-2026-research.md) covers SRC-001, 002 and
004 to 006, CourtListener dockets (011), and the FBI vault (vault.fbi.gov) and US Virgin
Islands releases. It also covers SRC-012, 013, 016, 018 and 021 below.

## Candidates

These are not integrated yet. The entry points are from memory and their status between
April and December 2026 is **unconfirmed** until the research note says otherwise.

| SRC | Source | Why it matters | Entry point | Format | Access | Priority |
|---|---|---|---|---|---|---|
| 012 | Palm Beach County Clerk | The court released the 2006 state grand jury records in 2024. The clerk holds the official copy of the FL material in SRC-006. | https://www.mypalmbeachclerk.com/ | PDF | Per-document | **now** |
| 013 | Doe v. United States, S.D. Fla. 9:08-cv-80736 | The victims' lawsuit over the 2008 non-prosecution deal. It names prosecutors and lawyers. | CourtListener/RECAP | JSON + PDF | CourtListener API | **now** |
| 014 | Maxwell appeal: 2nd Circuit and Supreme Court | Appeal orders and any later records about her sentence or custody | CourtListener | JSON + PDF | CourtListener API | later |
| 015 | DOJ OPR report (2020) and DOJ OIG report (2023) | Official findings on the deal and the jail death that name officials | https://www.justice.gov/opr, https://oig.justice.gov/ | PDF | Single documents | later |
| 016 | Senate Finance Committee (Wyden) | Treasury suspicious-activity report and bank-record findings that touch the financial organizations | https://www.finance.senate.gov/ | PDF | Press releases | **now** |
| 017 | USVI Superior Court probate and estate filings | Estate payouts, the co-executors (Indyke, Kahn), the victims' compensation fund | USVI Superior Court | PDF | Mostly offline | later |
| 018 | FAA aircraft registry | Who owned the aircraft and when (N908JE, N212JE and others); supports the flight-log edges | https://registry.faa.gov/database/ReleasableAircraft.zip | CSV in ZIP | Bulk download | **now** |
| 019 | SEC EDGAR | Filings for financial organizations already in the graph | https://www.sec.gov/edgar | JSON | Full API | later |
| 020 | MuckRock | FOIA results from the FBI and Bureau of Prisons that never reach the FBI vault | https://www.muckrock.com/ | PDF | Website and API. FOIA releases are US government works, but the **ToS bar commercial and derivative use and data mining**; MuckRock's own metadata is not publishable | later |
| 021 | Internet Archive / DocumentCloud mirrors of SRC-001 | Fallback copies if DOJ replaces or removes files, and a way to see what changed | https://web.archive.org/cdx/search/cdx, DocumentCloud API | JSON | APIs | **now** |
| 022 | rhowardstone/doj-rescan SHA-256 manifest of justice.gov (mirror) | Baseline for DOJ change detection: per-file status, size, SHA-256 and Last-Modified for 1,393,164 files | https://github.com/rhowardstone/doj-rescan/releases/tag/hashes-2026-09-14 | CSV.gz | GitHub release asset. **No licence declared** (not CC BY-NC-SA). SHA-256 hashes and scan dates are reproducible facts about public DOJ files and are published with attribution (ADR-010) | **now** |

## Attribution

Credit owed wherever the published data is used, one line per `attribution` in
`.kb/sources.cue`. The same credits appear in the README's source table, the site's
about panel, the comparison page footer, `LICENSE-DATA` and `docs/PUBLICATION.md`;
`just check-sources` fails when one of those lists misses a published source's credit. SRC-024 is
internal only (`published: false`), so its credit is owed only where its data is used.

<!-- attribution:start (scripts/check_sources.py checks this list against .kb/sources.cue) -->

- SRC-002: Epstein Document Archive (epsteininvestigation.org)
- SRC-003: Epstein Exposed (https://epsteinexposed.com)
- SRC-004: Person slugs from Epstein-research-data by Rye Howard-Stone (https://github.com/rhowardstone/Epstein-research-data), now CC BY-NC-SA 4.0. unify-graph reuses identifiers only, matched against v3.0.
- SRC-007: Citations found via DugganUSA (https://analytics.dugganusa.com)
- SRC-008: OpenSanctions (https://www.opensanctions.org)
- SRC-009: LittleSis (https://littlesis.org)
- SRC-011: Court records via CourtListener (Free Law Project, https://www.courtlistener.com)
- SRC-022: doj-rescan by Rye Howard-Stone (https://github.com/rhowardstone/doj-rescan)
- SRC-023: DOJ OCR text from epstein-data by kabasshouse (https://huggingface.co/datasets/kabasshouse/epstein-data), CC BY 4.0. unify-graph records only EFTA IDs found through it.
- SRC-025: IRS Form 990 Series Downloads, Internal Revenue Service (https://www.irs.gov/charities-non-profits/form-990-series-downloads). Public-disclosure records (IRC 6104), facts only.
- SRC-026: Federal Election Commission (https://www.fec.gov)
- SRC-028: Contains public sector information licensed under the Open Government Licence v3.0 — Companies House
- SRC-027: Legal Entity Identifier data from GLEIF (https://www.gleif.org), CC0
- SRC-029: Made with Natural Earth (https://www.naturalearthdata.com)

<!-- attribution:end -->

## Adding a source

1. Add an `srcNNN: {…}` entry to `_sources` in `.kb/sources.cue`. Entries are checked against `#Source`
   (the vendored `ext.#SourceFile` plus `role`, `status`, `licence` and `attribution?`). Check it with
   `cd .kb && mise exec -- cue vet -c=false .` and `mise exec -- cue export . -e _sources`; the export
   fails if a required field is missing.
2. Add a row to this file under **Candidates**, and move it to **Already integrated** once a
   script or `*_ids.cue` file uses it.
3. Name the source's sweep in `script` and the root `.cue` files it writes in `overlays`. Each overlay's
   line 1 must be `// GENERATED by <script>; do not edit by hand.` (ticket 48). List HAND-CURATED root
   files holding its data in `curated`. An active source without a script or overlays sets `exempt`
   (`deferred`, `subset`, `hand-curated` or `no-overlay`) and `exempt_reason`. `just check-sources`
   checks that the named files exist, that the headers agree, and that every GENERATED root file
   belongs to a source (ticket 49).
4. If the source sets `attribution` and is published, add its credit to every attribution list
   (see [Attribution](#attribution)); `just check-sources` fails until each one credits it.
