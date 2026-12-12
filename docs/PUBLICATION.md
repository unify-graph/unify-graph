# Dataset publication

**Updated:** 2026-12-10 · Ticket: [013](tasks/013-ckan-publication.md)

Internal how-to for making the unify-graph data findable and citable. Nothing
here has been submitted, registered or uploaded. Any note addressed to an outside
service or its staff is kept in the private drafts folder, not in the repository.

## Recommended order

Reversible steps first; the permanent one last.

1. **Google Dataset Search** (reversible). The site already carries a Schema.org
   `Dataset` block in `site/index.html`, and the site is public. Google indexes it
   on its own; nothing to submit. See [Dataset markup check](#dataset-markup-check)
   for the gaps.
2. **GitHub Releases** (reversible: a release can be edited or deleted). One
   versioned export bundle per data refresh. See [Release bundle](#release-bundle).
3. **Zenodo, later** (permanent). Archive a release that has passed the privacy
   scan and a human review, and only then reserve a DOI. Planned, not done. See
   [Zenodo plan](#zenodo-plan).

**CKAN:** no public CKAN instance fits an independent project. Use it only if an
institution offers to host a catalogue entry; the metadata below works there too.

## Metadata

| Field | Value |
|---|---|
| Title | unify-graph: a curated investigation graph of public records on the Jeffrey Epstein network |
| Short name (slug) | `unify-graph` |
| Type (Zenodo) | Dataset |
| Licence | Creative Commons Attribution 4.0 International (`CC-BY-4.0`) |
| Homepage | https://unify-graph.github.io/unify-graph/ |
| Source repository | https://github.com/unify-graph/unify-graph |
| Creator | unify-graph (project; see [Citation](#citation)) |
| Language | English |
| Temporal coverage | 1993/2026 (as declared in the site's Dataset markup) |
| Spatial coverage | Global |
| Update frequency | Irregular; a new version after each data refresh (see [Versioning](#versioning)) |

### Description

> unify-graph is a hand-curated graph of people, organizations, properties and
> aircraft that appear in public records about the Jeffrey Epstein network. Every
> entity is typed in CUE and cites the documents supporting its inclusion:
> US Department of Justice releases under the Epstein Files Transparency Act, court
> filings, congressional reports, and federal registries (FAA, SEC). Connections
> are curated; some carry their own citations and a confidence level. The dataset
> records what the public record shows and where it is incomplete. It marks
> entities whose evidence does not yet resolve to a registered document,
> connections recorded in one direction only, and references to entities not
> yet modeled. It also ships network-analysis measures (bridging, clustering,
> centrality) computed from the graph.
>
> Inclusion in the graph, or a connection between two entities, is not an
> allegation of wrongdoing. Entity citations can be checked against the source
> documents, and the gap report (`report.json`) lists claims that still lack a
> resolvable document.
>
> External identifiers (Wikidata, CourtListener, SEC CIK, FAA N-number and
> others) allow joining with other datasets. Data from sources under
> non-commercial or share-alike licences is reduced to bare identifiers (see
> Licence).

### Keywords

`network analysis`, `knowledge graph`, `public records`, `court records`,
`government documents`, `investigative research`, `open data`, `JSON-LD`, `CUE`,
`Epstein Files Transparency Act`, `provenance`, `data gaps`

Some catalogue forms reject spaces in tags; use hyphens there.

## Licence

The published data is **CC BY 4.0**. Anyone may reuse it, commercially too, with
attribution. The repository keeps that grant honest through two accepted
decisions in [`.kb/decisions.cue`](../.kb/decisions.cue):

- **ADR-009, licence boundary.** Non-commercial sources (OpenSanctions, the
  current rhowardstone release) are used internally for matching and review
  only. Published files carry facts only from CC BY-compatible or public-domain
  sources, plus **bare identifiers** with attribution. No property derived from
  non-commercial data is published.
- **ADR-010, facts, not expression.** The project publishes facts and
  identifiers from any source, with attribution, and never copies a source's
  own expression (its prose, summaries, curated selections or annotations).
  Government records (DOJ, courts, Congress) are public domain. Share-alike
  (LittleSis) and non-commercial (OpenSanctions) sources contribute IDs only.

### Attribution

Paste this list into the portal's attribution or "notes" field. Licence wording
comes from [`.kb/sources.cue`](../.kb/sources.cue) (checked 2026-12-09).

<!-- attribution:start (scripts/check_sources.py checks this table against .kb/sources.cue) -->

| SRC | Source | What the published data takes from it | Licence basis |
|---|---|---|---|
| 001 | US DOJ, Epstein Files Transparency Act data sets | EFTA document IDs, document metadata | US government work (public domain) |
| 002 | Epstein Document Archive (epsteininvestigation.org), frozen 2026-02-15 | Entity IDs | Own terms: research and lawful use, attribution requested |
| 003 | Epstein Exposed (https://epsteinexposed.com) | Person IDs | "Public Interest, Attribution Requested" |
| 004 | Epstein-research-data by Rye Howard-Stone (https://github.com/rhowardstone/Epstein-research-data) | Person slugs only, matched against v3.0 | Now CC BY-NC-SA 4.0; identifiers only (ADR-009) |
| 005 | US House Committee on Oversight releases | Document records, mentions | US government work (public domain) |
| 006, 011, 013, 014 | Court records; CourtListener (Free Law Project, https://www.courtlistener.com) | Docket and filing IDs, filing metadata | Public court records; CourtListener bulk data under Public Domain Mark 1.0 |
| 007 | DugganUSA EFTA search (citations found via DugganUSA, https://analytics.dugganusa.com) | EFTA IDs, which DOJ document mentions which entity, document-type labels | No open licence; facts verifiable in the DOJ record only (ADR-010) |
| 008 | OpenSanctions (https://www.opensanctions.org) | Entity IDs only | CC BY-NC 4.0; IDs only (ADR-009) |
| 009 | LittleSis (https://littlesis.org) | Entity IDs only | CC BY-SA 4.0; IDs only |
| 010 | Wikidata | QIDs and selected statements | CC0 1.0 |
| 016 | US Senate Committee on Finance | Document records, mentions | US government work (public domain) |
| 018 | FAA aircraft registry | N-numbers, registry records | US government work (public domain) |
| 019 | SEC EDGAR | CIKs | US government work (public domain) |
| 026 | Federal Election Commission (https://www.fec.gov) | Contribution dates, amounts, recipient committees, FEC filing and record IDs; candidate IDs. Never contributor addresses | US government work (public domain); 52 U.S.C. 30111(a)(4) bars soliciting or commercial use of contributor data |
| 028 | Contains public sector information licensed under the Open Government Licence v3.0 — Companies House | Company numbers, names, status, incorporation dates, SIC codes, previous names. Never registered office addresses or officers | Open Government Licence v3.0 |
| 027 | Legal Entity Identifier data from GLEIF (https://www.gleif.org) | LEIs; parent relationship records between entities | CC0 |
| 029 | Made with Natural Earth (https://www.naturalearthdata.com), via world-atlas 2.0.2 | The Geo Map's land outline only; no graph data | Public domain (world-atlas packaging ISC) |
| 022 | doj-rescan by Rye Howard-Stone (https://github.com/rhowardstone/doj-rescan) | SHA-256 hashes and scan dates of DOJ files | No licence declared; reproducible facts, attributed (ADR-010) |
| 023 | epstein-data by kabasshouse (https://huggingface.co/datasets/kabasshouse/epstein-data) | EFTA IDs only | CC BY 4.0; IDs only (ADR-013) |
| 025 | IRS Form 990 Series Downloads, Internal Revenue Service (https://www.irs.gov/charities-non-profits/form-990-series-downloads) | EINs, filed totals per tax year, grants to graph entities, document IDs (`irs990_summary.json`); no person named | Public-disclosure records (IRC 6104); facts only (ADR-010) |

<!-- attribution:end -->

Not listed: sources that contribute nothing to the published files (SRC-012, 015,
017, 020, 021 are evidence candidates or mirrors not yet used in an export).
`just check-sources` fails when this table misses the credit of a published source
with an `attribution` line in `.kb/sources.cue`; re-check the other columns by hand.

## Resources

The public files are what the site's deploy builds (`.github/workflows/pages.yml`
runs `build.sh`). Base URL: `https://unify-graph.github.io/unify-graph/data/`.
Sizes are from a local build on 2026-12-10 and change with every refresh.

| File | Format | Contents | Size |
|---|---|---|---|
| `graph.json` | JSON (node-link) | Entities as nodes with cluster, types and gap/structural metrics; connections as links with a bidirectional flag | ~275 KB |
| `entities.json` | JSON | Full entity records: types, cluster, connections, evidence, external IDs, dates, role | ~227 KB |
| `documents.json` | JSON | Registered documents: ID, type, date, source, which entities each mentions, mirror hashes | ~229 KB |
| `flows.json` | JSON | Financial flows between entities: amount (as text), currency, type, evidence | ~9 KB |
| `analysis.json` | JSON | Hop distance, sole connectors, evidence chains, structural measures | ~217 KB |
| `insights.json` | JSON | Derived findings: top bridges, research priorities, cluster connectivity | ~79 KB |
| `report.json` | JSON | Gap report: dangling references, missing evidence, undocumented entities, one-way connections | ~56 KB |
| `networkx.json` | JSON | NetworkX measures (betweenness, PageRank, eigenvector, k-core, communities) | ~52 KB (needs `.venv`) |
| `graph.toon` | TOON (text) | Compact tabular form of the graph for LLM use | ~35 KB (needs `.venv`) |
| `graph.gexf` | GEXF (XML) | The graph for Gephi | ~224 KB (needs `.venv`) |
| `graph.graphml` | GraphML (XML) | The graph in GraphML | ~175 KB (needs `.venv`) |
| `entities.ftm.jsonl` | JSON Lines (FollowTheMoney) | Entities, documents and links as FtM entities | ~417 KB (needs `.venv`) |
| `wikidata_enriched.json` | JSON | Wikidata QIDs and selected statements per entity | ~112 KB |
| `context.jsonld` | JSON-LD context | Term mapping to Schema.org, Dublin Core and FOAF ([SCHEMA-ORG.md](SCHEMA-ORG.md)) | ~2 KB |
| `linked_data.jsonld` | JSON-LD | Documents and financial flows as Schema.org nodes ([SCHEMA-ORG.md](SCHEMA-ORG.md)) | ~445 KB |

The deploy workflows also run `scripts/ftm_export.py` (since ticket 71), so
every file above is deployed and listed in the Dataset markup.

Named in ticket 013 but never built:

- The `external_ids.json` and `analysis_export.json` named in the original ticket
  do not exist. External IDs are inside `entities.json`.

## Dataset markup check

Google Dataset Search reads the `Dataset` JSON-LD in `site/index.html`.
Completed 2026-12-10 (ticket 71):

| Field | Present | Note |
|---|---|---|
| `name` | yes | |
| `description` | yes | Within the 50-5,000 character range. It quotes entity, connection and cluster counts; `just check-counts` keeps them in step with the graph |
| `url` | yes | |
| `license` | yes | CC BY 4.0 URL |
| `version` | yes | `version` in `CITATION.cff` (release label, `YYYY.MM.DD`) |
| `dateModified` | yes | `date-released` in `CITATION.cff` |
| `isAccessibleForFree` | yes | `true` |
| `creator` | yes | Organization `unify-graph` with url; no personal names |
| `distribution` | yes | One `DataDownload` (`name`, `description`, `encodingFormat`, `contentUrl`) per file in `site/data/`, plus the release zip on GitHub Releases |

`scripts/dataset_markup.py` owns `distribution`, `version`, `dateModified`,
`license`, `creator` and `isAccessibleForFree`; other fields are written by
hand. `just dataset-markup` (part of `just check`, after the build) fails when
a built `site/data/` file is missing from `distribution`, when `distribution`
lists a file the build did not produce, when a file has an extension with no
known media type, or when an owned field is stale. `just dataset-markup --fix`
rewrites the owned fields from the build output and `CITATION.cff`. Version and
date come from `CITATION.cff`, not the build clock, so a rebuild leaves
`site/index.html` unchanged. The check assumes a full build with `.venv`
(`just setup`); without it, the files only `.venv` produces are reported as
listed but not built.

Still open (recommended, not required):

- `creditText` with the attribution list, or a link to it;
- `variableMeasured` for the network measures ([SCHEMA-ORG.md](SCHEMA-ORG.md));
- `identifier` and `sameAs` once a DOI exists.

`site/robots.txt` allows all crawlers and names the sitemap, and the page has
no `noindex`, so crawling is not blocked.

### Validating by hand

`just dataset-markup` checks structure only. After a change to the markup, also
run Google's validator by hand:

1. `just build && just dataset-markup` must pass.
2. Open the Rich Results Test, https://search.google.com/test/rich-results.
   While the site is not served publicly (GitHub Pages is off, see
   `.github/workflows/pages.yml`), use the **Code** tab: paste the whole of
   `site/index.html` and run the test. Once the site is public again, the
   **URL** tab with https://unify-graph.github.io/unify-graph/ tests what is
   actually deployed.
3. Expect one **Dataset** item, valid, with no errors. Warnings about optional
   fields are fine; read them and decide.
4. Optionally paste the same code into the Schema.org validator,
   https://validator.schema.org/, which checks the vocabulary rather than
   Google's feature rules.

Neither tool needs an account. Indexing in Dataset Search takes days to weeks
after the page is public and crawlable.

## Versioning

- Version label: the release date, `YYYY.MM.DD` (for example `2026.12.10`), plus
  the `forgejo/main` commit it was built from.
- One release per data refresh. On Zenodo (later), each becomes a **new version**
  of the same record, so the concept DOI resolves to the latest.

## Release bundle

What a GitHub Release would hold (tag `data-YYYY.MM.DD`):

| Asset | Source |
|---|---|
| `unify-graph-data-YYYY.MM.DD.zip` | every file in `site/data/` from a full build (table under [Resources](#resources)), including `networkx.json`, `graph.toon` and `entities.ftm.jsonl` |
| `SHA256SUMS` | `sha256sum` of each file in the zip |
| `CITATION.cff` | repository root, with `version` and `date-released` set |
| `ATTRIBUTION.md` | the [Attribution](#attribution) section of this file |
| `LICENSE-DATA` | the data licence (checklist item 9) |

How to build it:

1. On the release commit of `forgejo/main`, create `.venv`
   (`just setup`, or `python3 -m venv .venv && .venv/bin/pip install -r requirements.txt`)
   so `build.sh` also writes `networkx.json`, `graph.toon`, `graph.gexf`,
   `graph.graphml` and `entities.ftm.jsonl`.
2. Set `version` and `date-released` in `CITATION.cff` to the new label, then
   `just build && just dataset-markup --fix`, and commit `site/index.html` with
   it. The Dataset markup then names the new version, date and release zip.
3. `just names-link && just check`: must exit 0 (includes the build, the
   Dataset markup check and the privacy scan).
4. `just privacy-site`: scans the built `site/data/` itself (gitignored, so
   `privacy-check` never sees it) for withheld names and secrets, with the same
   allowlist. Must report 0 findings with the local names file linked. Run it
   last, right before packaging, on the exact files you will zip.
5. Zip `site/data/` into a directory outside the repository, write
   `SHA256SUMS`, and copy the other assets beside it.
6. Review the zip (checklist below), then publish the GitHub repository through
   `just publish-github` as usual and create the release on the published tag.
   Never push the release commit to GitHub any other way.

## Zenodo plan

Planned, not started. Zenodo records are **permanent**: a published record
cannot be deleted or withdrawn, only marked, and its metadata stays public.

- Archive only a GitHub Release bundle that has already been out for a while,
  passed the privacy scan, and had a human review of its contents.
- Reserve the DOI only at that point (Zenodo's "reserve DOI" on the draft), not
  earlier.
- Upload the bundle files by hand. Do **not** enable Zenodo's GitHub
  integration: it archives the whole repository, including tracked `.kb/` files.
- Use the [Metadata](#metadata), [Licence](#licence) and [Citation](#citation)
  sections as the form contents; upload type Dataset.

## Citation

Paste-ready (APA-like):

> unify-graph. (2026). *unify-graph: a curated investigation graph of public
> records on the Jeffrey Epstein network* (Version 2026.12.10) [Data set].
> https://unify-graph.github.io/unify-graph/

[`CITATION.cff`](../CITATION.cff) at the repository root carries the same data
for GitHub's "Cite this repository" and, later, Zenodo. There is no DOI; add
one only after the Zenodo step.

## Before you publish (maintainer checklist)

Applies to every GitHub Release and, later, to the Zenodo deposit.

1. **Prefer reversible steps.** Dataset Search and GitHub Releases first; Zenodo
   only for a reviewed release (see [Recommended order](#recommended-order)).
2. **A Zenodo DOI is permanent.** A published record cannot be deleted or
   withdrawn. It can only be marked, and its metadata stays. Publish only a
   snapshot you would stand behind indefinitely.
3. **Upload the data snapshot, not the repository.** The bundle is built from
   `site/data/`; never the repository archive. GitHub adds source-code zip and
   tarball archives of the tagged tree to every release, and those include
   tracked `.kb/` files such as `.kb/candidates.cue`. That is acceptable only
   because the same tree is already public through the scrubbed mirror. Zenodo
   uploads stay `site/data`-only.
4. **Never include** `.kb/candidates.cue`, `.kb/candidates.local.cue`, any local
   names file, `.cache/`, or anything from `scripts/` caches.
5. **Run the privacy scan on the release snapshot.** `just check` (includes
   `privacy-check`, and `privacy-site` over the built `site/data/`) on the
   release commit, with the local names file linked (`just names-link`), must
   exit 0.
6. **Confirm the licence boundary on the snapshot.** Spot-check
   `entities.json` and `documents.json`: OpenSanctions, LittleSis and
   rhowardstone appear only as bare IDs; no DugganUSA-authored text; document
   descriptions are generic or short DOJ text.
7. **Keep ProPublica data out.** Resolved 2026-12-10: `propublica_enriched.json`
   is internal only (SRC-024; ProPublica's Data Terms forbid stand-alone
   redistribution). It is gitignored and build.sh no longer copies it, so it
   must not appear in the snapshot; `just check` (check-site-data) fails if it
   does.
8. **`wikidata_enriched.json` reviewed (2026-12-10).** Enrichment fetches only
   the allowlisted properties in `scripts/enrichment_allowlist.py` (ticket 72);
   family properties, residence, date of birth, cause of death, burial place
   and Find a Grave IDs are excluded, and `check_site_data` fails the build if
   one appears. A name-free audit of the person-valued organisation properties
   (`founded_by`, `owned_by`, `ceo`) found no family members. Two co-founders
   share a surname with a graph person by coincidence (Blockstream, Palantir);
   they are namesakes, not relatives. Re-run the audit if the allowlist grows.
9. **Licences decided.** `LICENSE` (MIT) covers the code and `LICENSE-DATA` the
   data. A deposit ships `LICENSE-DATA`; a code archive ships `LICENSE`.
10. **Add the DOI** (only after the Zenodo step) to `CITATION.cff`, the README
    and the site's Dataset markup, in one follow-up change.
