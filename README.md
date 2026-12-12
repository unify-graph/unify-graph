# Epstein Network — CUE Investigation Model

There are [many open-source Epstein network projects](https://github.com/topics/epstein-files) now — from [DugganUSA](https://analytics.dugganusa.com/epstein/)'s full-text search engine to [Andrew Walsh](https://github.com/Tsardoz)'s AI-powered OCR pipeline to graphs extracted automatically from the whole corpus. They process documents, extract entities, and build relationship graphs at scales this project can't match.

This project does something CUE is suited for that document processing isn't: **typed data modeling where the schema enforces completeness**. It uses [CUE](https://cuelang.org)'s type system so that constraint violations surface as structured leads:

- **Dangling references** = unknown persons of interest
- **Missing evidence fields** = unverified claims that need document citations
- **Type inconsistencies** = logical gaps (e.g. `FinancialEnabler` entities with no documented financial flows)
- **Cluster isolation** = entities disconnected from their own community

The result: 167 entities modeled in depth, where the data model itself tells you what to investigate next.

Site: <https://unify-graph.github.io/unify-graph/>

## What the graph holds

- **Entities.** 167 entities, 632 connections across 19 clusters. Most entities are people; the rest are organisations (banks, investment firms, shell companies, foundations, law firms), plus properties and an aircraft. Each has one manual cluster and one or more types (`Person`, `FinancialInstitution`, `Politician`, `FinancialEnabler`, …).
- **Connections.** Each entity lists the entities it connects to, so a connection is directed. 112 of the 632 connections are one-way: the other entity doesn't list a connection back. A connection can carry `connection_details`: a confidence (`high`, `medium`, `low`, or `unassessed`), a relationship type, a period and its own evidence.
- **Documents.** Evidence points at registered documents (`documents.cue` and the generated `documents_*.cue` files): DOJ EFTA files by EFTA ID, House Oversight items by Bates number, court filings by CourtListener docket, grand jury transcripts and exhibits, Senate Finance and other reports, an FAA registry record, FEC contribution records (one per person and election cycle), UK Companies House company records. The registry stores IDs, URLs and short citations, never full text. 281 of the 632 registered documents are stubs generated from DugganUSA citations: the DOJ file exists and mentions the entity, but nobody here has read it.
- **Evidence.** An entity's `evidence` maps document IDs to a strength tag (`documentary`, `testimonial`, `court_filing`, `financial_record`, `flight_log`, `email`, `photograph`, …). A citation counts only if its document is registered (ADR-005).
- **Documented.** An entity is *documented* when at least one evidence citation resolves to a registered document. CUE derives the flag; nobody sets it by hand (ADR-007). 167/167 entities are documented. Documented is not reviewed: see the DugganUSA stubs above.
- **Connection evidence.** A connected pair (either entity lists the other) is evidenced when the `connection_details` of either direction cite a registered document. 232 of the 372 connected pairs cite none (`report.unevidenced_connections`). `scripts/connection_evidence.py` lists candidate documents for them in `connection_evidence_review.cue` for human review (ticket 76).

### How entities enter

The graph has no size target (ADR-012). An entity enters only through the promotion rule (ADR-004, amended by ADR-007, ADR-011 and ADR-013):

1. **Candidate feeds raise names.** Epstein Exposed's person export is the candidate feed that counts. rhowardstone's v6 registry also raises names, but it is non-commercial and counts only as a lead, never as an extraction (ADR-009). Names that match an existing entity or alias are dropped; near-matches are marked as possible duplicates for a reviewer to resolve. Candidates are kept in `.kb/candidates.cue`, outside the published graph, with their status (`pending`, `promoted`, `rejected`, `excluded`) and the reason. A rejected or excluded name stays suppressed until a new extraction turns up; a name excluded to protect a victim or minor is never re-raised.
2. **Two independent extractions.** A candidate needs at least two extractions by different parties; reading the same DOJ corpus is allowed. Besides Epstein Exposed, extractions come from the text of registered documents we hold (House Oversight transcripts and report, the Senate Finance report), a DugganUSA name search (EFTA IDs only), and the kabasshouse OCR of the DOJ release (ADR-013). The OCR corpus counts only for text kabasshouse produced itself, never for photo descriptions or for rhowardstone's OCR, and its recovered-redactions layer is never downloaded. Because the Exposed feed and the OCR corpus are the easiest extractions to get, the review queue lists candidates with any other extraction first and marks the rest `weak_only`.
3. **A connection to the graph.** At least one connection to an existing entity. It enters at confidence `low` until a registered document backs it.
4. **Human review.** A person approves each promotion, in batches of at most 20. Doc and flight counts only rank the queue.

**Excluded classes** are never promoted: victims or alleged victims who have not publicly self-identified, minors, names redacted in the source, surname-only or unresolvable names, places or organisations with no connection to the graph, and people who appear only in a contact book or phone list.

**Names are hashed by default** (ADR-011). A candidate's name is committed in plain text only when the source marks the person as a public figure or role holder, or a reviewer has verified that they identified themselves publicly. Every other candidate is committed only as a salted hash; the names stay in a local, uncommitted file that reviewers read.

## Why CUE?

CUE is a configuration language with types, constraints, and unification — designed for infrastructure-as-code, not journalism. That's what makes it interesting here.

Most network analyses start with raw data and compute metrics at query time or in the browser. This project defines a **typed schema** for entities, connections, evidence, and financial flows, then lets CUE's compiler do the analysis:

- `cue vet` catches referential integrity errors — if you reference a connection that doesn't exist, it fails. That failure is a lead.
- `cue export` unifies all data and pre-computes the metrics (gap counts, bridge analysis, BFS hop distance) into static JSON. The browser does almost no computation; NetworkX metrics come from a Python step in the build.
- The schemas are closed: a misspelt or undeclared field on an entity, document, flow or event fails `cue vet`. New fields go into `vocab.cue` first.
- Adding an entity means satisfying the schema — you must declare a cluster, connection set, and evidence map. Empty evidence maps are valid but flagged.
- CUE unification merges data across files — `external_ids.cue` adds Wikidata QIDs as an additive overlay. If a QID targets an entity key that doesn't exist, `cue vet` fails. The type system validates external ID assignments at compile time.

```
*.cue files  →  cue vet  →  cue export  →  JSON  →  static D3 site
```

**167 curated entities vs. graphs of extracted names many times larger** is a deliberate tradeoff. NLP extraction gives breadth — name co-occurrence across thousands of documents. Typed modeling gives depth — every evidence citation resolves to a registered document, every gap is classified and ranked. Both are useful. This is the depth side.

## What the model shows

- **Sole connectors** — 53 cluster pairs depend on a single entity for their direct link. The graph is hub-and-spoke: the central entity is linked to almost every other entity, so nearly every pair of clusters is also connected through it. A sole connector marks where a second direct link may be missing from the data, not a point whose removal splits the graph. See the [sole connectors view](https://unify-graph.github.io/unify-graph/#view=bridges) and the [structural analysis](https://unify-graph.github.io/unify-graph/#view=structural).
- **Work queue** — 167/167 entities are documented: at least one evidence citation resolves to a registered document (ADR-007). Cited is weaker: a citation to a document ID that isn't registered doesn't count. Documented isn't reviewed either: 281 of the 632 registered documents are stubs generated from DugganUSA citations, not documents anyone here has read. The [evidence gap scatter](https://unify-graph.github.io/unify-graph/) shows entities with many corpus mentions and few citations, the best candidates for document linking.
- **Perspective bias** — 112 of the 632 connections are one-way. A one-way connection records that one entity's file names the other, not that the relationship runs in one direction. The graph is the investigation's view, not the network's actual topology.

## Graph analysis: infrastructure patterns adapted

The analysis layer adapts patterns from infrastructure dependency analysis (fan-in, cascade failure, single points of failure) to investigative network modeling:

| Infrastructure Pattern | Investigation Adaptation |
|----------------------|--------------------------|
| Transitive dependency closure (DAG) | BFS hop distance (cycle-safe, 4 waves) |
| Single points of failure | Sole connectors: only bridge between cluster pairs |
| Health/degradation propagation | Evidence dependence: which entities rest on a single document |

Key difference: infrastructure graphs are directed acyclic (`depends_on`). Social networks are bidirectional and cyclic. Solved by pre-computing an undirected adjacency matrix and using BFS waves instead of transitive closure.

## Visualization

Nine views, all rendering pre-computed JSON:

1. **Graph + Entity Inspector** — click any node to see known info, gaps, NetworkX metrics, external IDs, investigative leads and a live DugganUSA search. Three color modes: manual clusters, algorithmic communities (greedy modularity, hub removed), betweenness with the hub removed. Domain filters (legal, financial, political, core). Two toggles: hide the central entity so the rest rearranges, and colour links by whether they cite a registered document.
2. **Matrix** — adjacency matrix grouped by cluster or community; cell colour shows whether a link cites a registered document; the central entity can be hidden; a list of the linked pairs that cite none
3. **Gap Dashboard** — sortable table of all entities with gap category filters
4. **Money Flows** — recorded payments, transfers, investments and settlements, payers on the left and recipients on the right, with amounts, dates and cited documents in a table
5. **Evidence Gaps** — corpus mentions vs. evidence citations; high-mention entities with few citations are work prioritization targets
6. **Structural** — tabs: sole connectors (entities that are the only one in their cluster with a recorded direct link to another cluster), reach (entities per hop from the centre: 95% are 1 hop away, with a table of the remaining 8), structural holes, cluster density, bridge redundancy, dependants, cluster affinity, betweenness ranking with the hub removed and rank ranges, NetworkX structural metrics
7. **Evidence Map** — documents by source, a filterable list of documents with the entities they are cited for, and the entities resting on a single document; a table of documents cited per entity by source family
8. **Geo Map** — entities with a recorded location, with their connections; places too close to tell apart are drawn side by side with a line to the location
9. **Timeline** — entities with first and last appearance dates, against key events in the case; a strip of registered documents per year on the same year scale

The header's **Show undocumented** switch hides undocumented entities in every view that draws entities. Counts and analysis always use the full graph; the switch only changes what is drawn. While every entity is documented the switch is inactive.

### Reading the graph

- **Node size** = total connection degree
- **Dashed, faded node** = undocumented (no registered document yet)
- **Node ring** = gap severity (red = 3+ gaps, orange = 1-2 gaps)
- **Edge style** = solid (both entities list the connection) / dashed (one-way)
- **Color mode toggle** = Clusters (manual), Communities (NetworkX greedy modularity on the graph without the hub), Betweenness (heatmap, hub removed)

## How this compares

These projects fall into layers. Most do 1–3. This project does layer 4 — it consumes outputs from layers 1–3 and adds typed modeling on top.

| Layer | What it does | Projects |
|-------|-------------|----------|
| **1. Archive** | Collect, OCR, and host raw documents | [FULL_EPSTEIN_INDEX](https://github.com/theelderemo/FULL_EPSTEIN_INDEX), [epstein-docs](https://github.com/epstein-docs/epstein-docs.github.io) |
| **2. Search** | Full-text search + entity tagging over the corpus | [DugganUSA](https://analytics.dugganusa.com/epstein/), [epstein-archive](https://github.com/ErikVeland/epstein-archive), [Epstein Files Project](https://github.com/Tsardoz) |
| **3. Extract → Visualize** | NLP/LLM extracts entities from documents, renders a graph | [phelix001](https://github.com/phelix001/epstein-network), [maxandrews](https://github.com/maxandrews/Epstein-doc-explorer), [SvetimFM](https://github.com/SvetimFM/epstein-files-visualizations), [OWL-DOJ](https://github.com/consigcody94/OWL-DOJ-Epstein-Analysis), [DanHouseman](https://github.com/DanHouseman/epstein-files-analysis) |
| **4. Typed model → Schema enforcement** | CUE type system enforces completeness; constraint violations = structured leads | **unify-graph** |

### Different tool, different job

Most projects in this space start from documents:

```
Documents → OCR → NLP/LLM → Entities → Graph
```

They differ in scale (a few dozen entities to whole-corpus graphs), extraction method (regex to Claude AI), and visualization (2D force to 3D cloud). CUE can't compete at document processing — that's not what it's for.

This project starts from a reviewed model and adds what CUE *is* good at — referential integrity, type constraints, and pre-computed derived metrics:

```
Entities → Typed Schema → Constraint Violations → Structured leads
```

167 entities modeled in CUE. The compiler enforces that every reference resolves, every type is consistent, every constraint is satisfied. When something *doesn't* satisfy the schema, that's not a bug — it's a lead:

- **Dangling reference** → someone mentions a person not yet modeled. Who are they?
- **Empty evidence map** → entity exists in the graph but no document citation. Unverified.
- **FinancialEnabler with no flows** → the type says they moved money but no flow is documented.
- **Sole connector** → one entity is the only recorded direct link between two clusters. The clusters stay connected through other paths; the lead is whether other direct links are missing from the data.

### Detailed comparison

| | DugganUSA | phelix001 | maxandrews | SvetimFM | OWL-DOJ | epstein-archive | FULL_EPSTEIN_INDEX | **unify-graph** |
|---|---|---|---|---|---|---|---|---|
| **Layer** | Search | Extract→Viz | Extract→Viz | Extract→Viz | Extract→Viz | Search | Archive | **Typed model** |
| **Core question** | What's in the docs? | Who connects? | What relationships? | What clusters? | Sufficient for conviction? | What's in the corpus? | Where are the files? | **What's incomplete?** |
| **Docs indexed** | 71k+ | 19,154 | House Oversight | 69k chunks | 14,674 | 51k+ | ~20k pages + DOJ + FBI | **Registers documents by ID (DOJ EFTA, House Oversight, court dockets); stores no full text** |
| **Entities** | — | 47 | 15k+ triples | 31 | 30+ | 86k | — | **167 (typed, curated)** |
| **Entity method** | API search results | pdfplumber + regex | Claude AI + dedup | Ollama embeddings | OWL autonomous | NLP pipeline | OCR text | **Candidate feeds, two-source corroboration, human review into CUE** |
| **Analysis** | Preset visualizations | Co-occurrence | Cluster filtering | Embedding clusters, RAG | Legal framework | Full-text search | — | **Sole connectors, evidence chains, BFS, structural analysis, NetworkX (betweenness, PageRank, community detection, k-core)** |
| **Completeness enforcement** | — | — | — | — | — | — | — | **CUE type constraints** |
| **External ID reconciliation** | — | — | — | — | — | — | — | **115/167 Wikidata QIDs**, plus Epstein Exposed, LittleSis, OpenSanctions, CourtListener, FAA and SEC IDs |
| **Tech** | Custom backend | Python + vis-network | React + Claude + SQLite | Python + Plotly + Ollama | Vanilla JS + D3 | React + Express + SQLite | CSV + GDrive | **CUE + Python/NetworkX + D3 (static, zero backend)** |

### Complementary, not competing

This project consumes DugganUSA's API (via `scripts/discover.py` and `scripts/duggan_sweep.py`) for corpus mention counts and document citations. Layer 1–3 projects tell you what's *in* the documents. This project adds typed modeling on top — enforcing completeness requirements that surface what's still incomplete. It depends on those layers, not replaces them.

See the [full interactive comparison](https://unify-graph.github.io/unify-graph/compare.html) on the project site (source: [`site/compare.html`](site/compare.html)).

## Build & run

Requires [CUE](https://cuelang.org/docs/install/), Python 3 (for NetworkX analysis) and [`just`](https://github.com/casey/just).

```bash
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt   # one-time setup
./build.sh                              # validate + export + NetworkX analysis
python3 -m http.server -d site 8080     # serve locally
just check                              # vet, .kb vet, build, published-figure check
```

`scripts/check_counts.py` checks every figure quoted in this README and on the site against the CUE data; `--fix` rewrites stale ones.

## Refreshing enrichments

Run `./build.sh` first: the DugganUSA script reads `site/data/entities.json`. The Wikidata and OpenSanctions scripts read entities straight from CUE (`cue export -e entities .`), so they never see a stale build.

```bash
./build.sh

# Epstein Exposed (v2 CSV export, cached in .cache/exposed/; --refresh re-downloads,
# one request, anonymous limit 100/h). Writes epstein_exposed_ids.cue and keeps
# existing IDs; --stdout prints the overlay instead, --dry-run only reports.
python3 -I scripts/epstein_exposed_sweep.py --refresh
git diff epstein_exposed_ids.cue

just wikidata                                     # → external_ids.cue, scripts/wikidata_qids.json, review queue
.venv/bin/python3 scripts/littlesis_enrich.py     # → littlesis_ids.cue
.venv/bin/python3 scripts/duggan_sweep.py         # → duggan_evidence.cue, documents_generated.cue

./build.sh && git diff --stat
```

`scripts/epstein_archive_sweep.py` reads a frozen Wayback capture from 2026-02-15. epsteininvestigation.org was retired in late May 2026 and its data didn't move anywhere, so the overlay won't change unless graph entities do.

Other sweeps: `house_oversight_sweep.py`, `courtlistener_sweep.py` (needs an API token), `faa_registry.py`, `sec_edgar.py`, `doj_rescan_mirror.py`, and `candidate_sweep.py`, which writes `.kb/candidates.cue`. Each source's script and the files it writes are listed in `.kb/sources.cue`.

### OpenSanctions (self-hosted yente)

`scripts/opensanctions_reconcile.py` matches entities against a local [yente](https://github.com/opensanctions/yente) instance. `deploy/yente/compose.yml` pins Elasticsearch 9.4.10 + yente 5.5.0 with the non-commercial `civic` manifest (no token). Ports bind to `127.0.0.1` only. Needs `podman-compose` and about 4 GB of RAM.

```bash
just yente-up         # start Elasticsearch + yente; first start downloads and indexes the dataset (slow)
just yente-logs       # watch indexing progress
just yente-ready      # prints "ready" once yente can answer /match (fails until then)
just opensanctions    # run the reconcile → opensanctions_ids.cue + scripts/opensanctions_results.json
just yente-down       # stop it (the index volume is kept for next time)
```

### Review decisions for Wikidata and OpenSanctions IDs

Name matching alone can't tell namesakes apart. yente scores Donald Trump and Donald Trump Jr. both at 1.00 for "Donald Trump", and Wikidata's top search hit for "Steve Cohen" is the congressman. So both reconcile scripts follow one policy (`scripts/reconcile_common.py`):

- `reconcile_review.cue` holds every human decision, per entity and source: `confirmed` (use this ID), `rejected` (never use these IDs, with a reason), `none` (no valid ID exists) and `notes`. The scripts read it and never write it.
- IDs already in `external_ids.cue` / `opensanctions_ids.cue` are kept unless rejected.
- The only IDs added automatically are OpenSanctions records whose ID is the entity's exact Wikidata QID, with agreeing names and birth years.
- Every other candidate goes to the review queue in `scripts/opensanctions_results.json` / `scripts/wikidata_results.json`. To accept one, add `confirmed` in `reconcile_review.cue` and rerun. To silence a namesake, add it under `rejected`.
- A run that would change or drop an accepted ID with no review entry refuses to write. `--out-dir DIR` writes to DIR instead (dry run).

`just reconcile-test` runs the policy's unit tests.

To use yente on another host, set `YENTE_URL` (default `http://localhost:8000`):

```bash
YENTE_URL=http://<host>:8000 .venv/bin/python3 scripts/opensanctions_reconcile.py
```

## Data pipeline

| Export | Contents |
|--------|----------|
| `graph` | D3-ready node-link format with gap flags, `documented`, degree, bridge analysis |
| `insights` | Top bridges, research priorities, multi-flag entities, cluster connectivity |
| `analysis` | Hop distance (BFS), sole connectors, evidence chains |
| `report` | Gap analysis — dangling connections and evidence, missing evidence, undocumented entities, orphans, one-way connections, type inconsistencies, cluster isolation, flow evidence gaps |
| `networkx` | Betweenness (with and without the hub, with rank ranges), PageRank, eigenvector, community detection, k-core decomposition, structural metrics. All on the undirected graph |
| `graph.toon` | TOON compact format — about 87% smaller than graph.json, for LLM context |
| `entities.ftm.jsonl` | FollowTheMoney entities (people, companies, payments, documents) |
| `graph.gexf` / `graph.graphml` | GEXF and GraphML for Gephi, Cytoscape and similar tools |
| `wikidata_enriched` | Wikidata SPARQL data for matched entities (descriptions, properties; no family members or email addresses) |
| `entities` / `flows` / `documents` | Raw data |

## Data sources and licences

Sources are registered in [`.kb/sources.cue`](.kb/sources.cue) with a role, a status and a licence, and described in [`docs/sources/README.md`](docs/sources/README.md). The roles are: *ID overlay* (identifiers on existing entities), *evidence* (citations to registered documents), *candidate feed* (may propose new entities), *mirror* (alternate copies and hashes of documents) and *extraction* (corroborates candidates only).

**Licences.** Code (scripts, site HTML/JavaScript, build and CI files) is MIT: see [`LICENSE`](LICENSE). The data (root `*.cue` files and `site/data/`) is CC BY 4.0: see [`LICENSE-DATA`](LICENSE-DATA), which also holds the per-source attribution list. ProPublica Nonprofit Explorer data (`propublica_enriched.json`, in the shared cache) is an internal lead only: it is never committed or published, and stays under ProPublica's Data Terms of Use. The site links to each foundation's Nonprofit Explorer page by EIN instead.

The published graph carries facts and identifiers, never a source's expression: no copied prose, descriptions, summaries or annotations (ADR-010). Facts are not copyrightable, and government and court records are public domain. Non-commercial sources are used internally for matching and review; only their bare IDs are published, with attribution (ADR-009).

<!-- attribution:start (scripts/check_sources.py checks this table against .kb/sources.cue) -->

| Source | Role | What is published |
|---|---|---|
| DOJ EFTA data sets (incl. grand jury transcripts and exhibits) | evidence | Registered documents by EFTA ID. Public domain |
| House Oversight Committee releases | evidence | Documents by Bates ID or URL, short citations. Public domain |
| Senate Finance Committee (Wyden report) | evidence | Document citations. Public domain |
| [CourtListener](https://www.courtlistener.com) (Free Law Project; incl. Doe v. United States, Maxwell appeal) | evidence, ID overlay | Docket IDs and filing metadata. Court records; bulk data under the Public Domain Mark |
| FAA aircraft registry | evidence, ID overlay | N-numbers on aircraft. Public domain |
| SEC EDGAR | evidence, ID overlay | CIKs on organisations. Public domain |
| [GLEIF](https://www.gleif.org) | evidence, ID overlay | Legal Entity Identifiers on organisations, and direct and ultimate parent relationships between entities already in the graph. CC0 |
| UK Companies House Free Company Data Product | evidence, ID overlay | Company numbers on organisations and one registry record per company (name, status, incorporation date, SIC codes); never registered office addresses or officers. Contains public sector information licensed under the Open Government Licence v3.0 — Companies House |
| [Federal Election Commission](https://www.fec.gov) bulk data | evidence, ID overlay | Contributions by people in the graph: date, amount, recipient committee, FEC filing and record IDs (never addresses); FEC candidate IDs on politicians. Public domain; contributor data may not be used for soliciting or commercial purposes |
| [DugganUSA](https://analytics.dugganusa.com/epstein/) | evidence | EFTA IDs, which DOJ document mentions which entity, a document-type label. Facts only, never DugganUSA text: "citations found via DugganUSA" |
| [Epstein Exposed](https://epsteinexposed.com) | ID overlay, candidate feed | Person IDs. Attribution requested |
| [Epstein-research-data](https://github.com/rhowardstone/Epstein-research-data) (rhowardstone) | ID overlay, candidate feed | Bare IDs matched against v3.0. Now CC BY-NC-SA 4.0: v6 is an internal lead only |
| [Wikidata](https://www.wikidata.org/) | ID overlay | QIDs (115/167 QIDs) and SPARQL enrichment (no family relationships or email addresses). CC0 |
| [LittleSis](https://littlesis.org) | ID overlay | Bare IDs only (CC BY-SA 4.0) |
| [OpenSanctions](https://www.opensanctions.org) | ID overlay | Bare IDs only (CC BY-NC 4.0) |
| Epstein Document Archive (epsteininvestigation.org) | ID overlay (source defunct) | Frozen IDs from a 2026-02-15 capture; the site retired in May 2026 |
| [doj-rescan](https://github.com/rhowardstone/doj-rescan) (rhowardstone) | mirror | SHA-256 hashes and scan dates of DOJ files |
| [kabasshouse/epstein-data](https://huggingface.co/datasets/kabasshouse/epstein-data) | extraction | Nothing beyond EFTA IDs; used internally to corroborate candidates |
| [ProPublica Nonprofit Explorer](https://projects.propublica.org/nonprofits/) | lead (SRC-024), internal only | EINs and IRS 990 figures for foundations, kept in the shared cache (regenerate with `scripts/propublica_enrich.py`) and never published: ProPublica's Data Terms of Use forbid stand-alone redistribution. Used to rank which foundations to examine; the graph cites the IRS filing instead. The site only links to each foundation's Nonprofit Explorer page by EIN |
| [IRS Form 990 Series Downloads](https://www.irs.gov/charities-non-profits/form-990-series-downloads) | evidence, ID overlay, candidate feed (SRC-025) | E-filed 990, 990-PF and 990-EZ returns (tax years 2018 on) as `IRS990-<EIN>-<YYYYMM>` documents with filed totals, EINs on foundations, grants to existing organisations as flows; a per-foundation, per-year summary published as `site/data/irs990_summary.json`. People named in returns enter only as hashed candidates. Public records; facts only |
| [Natural Earth](https://www.naturalearthdata.com) 1:110m land (world-atlas 2.0.2) | display (SRC-029) | Nothing in the graph; the Geo Map draws its land outline from it. Made with Natural Earth. Public domain |

<!-- attribution:end -->

Registered but not yet swept: Palm Beach County Clerk, DOJ OPR/OIG reports, USVI probate filings, MuckRock (no automated sweeps under its terms), and Internet Archive / DocumentCloud mirrors.

## Structure

```
*.cue                  CUE source of truth (package creeps)
  vocab.cue            Closed schemas (#Entity, #Document, #Flow, #Event, #ConnectionDetail)
  validate.cue         Validation checks, derived `documented` flag, report export
  exports.cue          Graph/insights exports with CUE unification
  analysis.cue         BFS reachability, sole connectors, structural analysis
  people.cue           Person entities
  organizations.cue    Organization entities
  financial_*.cue      Financial institution entities
  properties.cue       Property entities
  documents.cue        Hand-registered documents
  documents_*.cue, *_documents.cue   Generated document registries (DugganUSA, House Oversight, grand jury, ...)
  *_evidence.cue       Generated evidence overlays
  *_ids.cue, external_ids.cue        Generated external ID overlays (Wikidata QIDs for 115/167 entities)
  reconcile_review.cue Human decisions on Wikidata and OpenSanctions IDs

.kb/                   Knowledge base (package kb, not published)
  sources.cue          Source registry: role, status, licence, attribution
  decisions.cue        ADRs
  candidates.cue       Candidate record (names hashed by default)

scripts/               Sweeps, analysis & checks
  analyze.py           NetworkX graph analysis (betweenness, PageRank, communities, k-core)
  toon_export.py       TOON compact export for LLM context
  ftm_export.py        FollowTheMoney export
  candidate_sweep.py   Candidate feeds + corroboration → .kb/candidates.cue
  check_counts.py      Published figures vs. the data
  privacy_scan.py      Withheld-name and secrets scan
  *_sweep.py, *_enrich.py, *_reconcile.py   Source sweeps

site/                  Static visualization
  index.html           Markup and Dataset JSON-LD; 10 views, 3 color modes
  css/site.css         Styles, including the narrow-screen layout
  js/                  core, graph, one file per view, a11y, app (classic scripts, no build step)
  vendor/              D3, topojson and the land outline, served locally
  compare.html         Comparison page vs other Epstein projects
  methods.html         How entities enter, what each measure is and its limits
  entity/              One static noindex page per entity (build output, scripts/entity_pages.py)
  data/*.json          Pre-computed exports (generated by build.sh)
  data/context.jsonld  JSON-LD context for semantic web interoperability
  data/linked_data.jsonld  Documents and flows as Schema.org JSON-LD

docs/                  Source catalog, research notes, tasks
GLOSSARY.md            Domain terms
build.sh               Validate + export + NetworkX pipeline
justfile               Checks and sweep recipes
requirements.txt       Python deps (networkx, numpy, scipy)
```

## Contributing

To add evidence, documents or connections: edit the relevant `.cue` file and run `just check`. CUE will tell you if your additions break referential integrity — and that's the point. The schemas are closed, so a new field goes into `vocab.cue` first.

New entities go through the promotion rule above (ADR-004), not a direct edit. Decisions are recorded as ADRs in `.kb/decisions.cue`; terms are defined in `GLOSSARY.md`.
