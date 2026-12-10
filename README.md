# Epstein Network — CUE Investigation Model

There are [15+ open-source Epstein network projects](https://github.com/topics/epstein-files) now — from [DugganUSA](https://analytics.dugganusa.com/epstein/)'s 71k-document search engine to [Andrew Walsh](https://github.com/Tsardoz)'s AI-powered OCR pipeline to SomaliScan's 1.5M-node graph. They process documents, extract entities, and build relationship graphs at scales this project can't match.

This project does something CUE is suited for that document processing isn't: **typed data modeling where the schema enforces completeness**. It uses [CUE](https://cuelang.org)'s type system so that constraint violations surface as structured leads:

- **Dangling references** = unknown persons of interest
- **Missing evidence fields** = unverified claims that need document citations
- **Type inconsistencies** = logical gaps (e.g. `FinancialEnabler` entities with no documented financial flows)
- **Cluster isolation** = entities disconnected from their own community

The result: 164 entities modeled in depth, where the data model itself tells you what to investigate next.

## Why CUE?

CUE is a configuration language with types, constraints, and unification — designed for infrastructure-as-code, not journalism. That's what makes it interesting here.

Most network analyses start with raw data and compute metrics at query time or in the browser. This project defines a **typed schema** for entities, connections, evidence, and financial flows, then lets CUE's compiler do the analysis:

- `cue vet` catches referential integrity errors — if you reference a connection that doesn't exist, it fails. That failure is a lead.
- `cue export` unifies all data and pre-computes every metric (gap counts, bridge analysis, BFS hop distance, exposure cascades) into static JSON. The browser does zero computation.
- Adding an entity means satisfying the schema — you must declare a cluster, connection set, and evidence map. Empty evidence maps are valid but flagged.
- CUE unification merges data across files — `external_ids.cue` adds Wikidata QIDs as an additive overlay. If a QID targets an entity key that doesn't exist, `cue vet` fails. The type system validates external ID assignments at compile time.

```
*.cue files  →  cue vet  →  cue export  →  JSON  →  static D3 site
```

**164 curated entities vs. 1.5M extracted nodes** is a deliberate tradeoff. NLP extraction gives breadth — name co-occurrence across thousands of documents. Typed modeling gives depth — every connection is directional, every evidence citation resolves to a document ID, every gap is classified and ranked. Both are useful. This is the depth side.

## What the model shows

- **Fragility** — 51 cluster pairs depend on a single bridge entity. The graph looks dense but is actually hub-and-spoke. Example: Virginia Giuffre is the only link between the victim cluster and three others (core, allegations, legal). If her testimony is discredited, those connections disappear from the public record. See the [sole connectors view](https://unify-graph.github.io/unify-graph/) and [structural analysis](https://unify-graph.github.io/unify-graph/) for the full SPOF breakdown.
- **Work queue** — 164/164 entities are documented: at least one evidence citation resolves to a registered document (ADR-007). Cited is weaker: a citation to a document ID that isn't registered doesn't count. Documented isn't reviewed either: 282 of the 484 registered documents are stubs generated from DugganUSA citations, not documents anyone here has read. The site draws undocumented entities dashed and faded, lists them in the Gap Dashboard's Undocumented card, and can hide them with the "Show undocumented" switch. The [evidence gap scatter](https://unify-graph.github.io/unify-graph/) shows entities with many corpus mentions and few citations, the best candidates for document linking.
- **Perspective bias** — most connections are one-way. We modeled "Epstein → Deutsche Bank" from investigation records, but Deutsche Bank doesn't connect back — because the model reflects who investigators connected to whom, not mutual relationships. The graph is the investigation's view, not the network's actual topology.

## Graph analysis: infrastructure patterns adapted

The analysis layer adapts patterns from infrastructure dependency analysis (fan-in, cascade failure, SPOF detection) to investigative network modeling:

| Infrastructure Pattern | Investigation Adaptation |
|----------------------|--------------------------|
| Transitive dependency closure (DAG) | BFS hop distance (cycle-safe, 4 waves) |
| Blast radius: what breaks if X goes down | Exposure cascade: who's at risk if X cooperates |
| Single points of failure | Sole connectors: only bridge between cluster pairs |
| Health/degradation propagation | Evidence integrity: if a document is discredited, which entities lose their evidence base |

Key difference: infrastructure graphs are directed acyclic (`depends_on`). Social networks are bidirectional and cyclic. Solved by pre-computing an undirected adjacency matrix and using BFS waves instead of transitive closure.

## Visualization

Eight views, all rendering pre-computed JSON:

1. **Force Graph + Entity Inspector** — click any node to see known info, gaps, NetworkX metrics, and investigative leads. Three color modes: manual clusters, algorithmic communities (greedy modularity), bottleneck heatmap.
2. **Gap Dashboard** — sortable table of all entities with gap category filters
3. **Sole Connectors** — entities that are the only bridge between two cluster worlds
4. **Exposure Cascade** — if entity X cooperates, who's exposed at wave 1 (direct) and wave 2 (second-degree)
5. **Evidence Gap Scatter** — corpus mentions vs. evidence citations; high-mention entities with zero evidence are work prioritization targets
6. **Cluster Chord Diagram** — cross-cluster connection volume with SPOF highlighting
7. **Structural Analysis** — clustering coefficient, power asymmetry, cluster density, bridge redundancy, cascading orphans, cluster affinity, bottleneck ranking
8. **BFS Reach** — radial layout showing hop distance from Epstein. 95% of entities are 1 hop away; edges reveal which intermediaries connect the remaining 8

### Reading the graph

- **Node size** = total connection degree
- **Node opacity** = evidence coverage (opaque = has evidence, ghost = unverified)
- **Node ring** = gap severity (red = 3+ gaps, orange = 1-2 gaps)
- **Edge style** = solid (bidirectional) / dashed (one-way claim)
- **Color mode toggle** = Clusters (manual), Communities (NetworkX greedy modularity), Bottleneck (heatmap by composite score)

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

They differ in scale (47 entities to 1.5M nodes), extraction method (regex to Claude AI), and visualization (2D force to 3D cloud). CUE can't compete at document processing — that's not what it's for.

This project starts from a hand-curated model and adds what CUE *is* good at — referential integrity, type constraints, and pre-computed derived metrics:

```
Entities → Typed Schema → Constraint Violations → Structured leads
```

164 entities modeled in CUE. The compiler enforces that every reference resolves, every type is consistent, every constraint is satisfied. When something *doesn't* satisfy the schema, that's not a bug — it's a lead:

- **Dangling reference** → someone mentions a person not yet modeled. Who are they?
- **Empty evidence map** → entity exists in the graph but no document citation. Unverified.
- **FinancialEnabler with no flows** → the type says they moved money but no flow is documented.
- **Sole connector** → one person is the only bridge between two clusters. Discredit them, the connection vanishes.
- **Exposure cascade** → pre-computed BFS: if X cooperates, who's within 2 degrees? High reach is expected in hub-and-spoke networks — the value is identifying who's NOT reachable.

### Detailed comparison

| | DugganUSA | phelix001 | maxandrews | SvetimFM | OWL-DOJ | epstein-archive | FULL_EPSTEIN_INDEX | **unify-graph** |
|---|---|---|---|---|---|---|---|---|
| **Layer** | Search | Extract→Viz | Extract→Viz | Extract→Viz | Extract→Viz | Search | Archive | **Typed model** |
| **Core question** | What's in the docs? | Who connects? | What relationships? | What clusters? | Sufficient for conviction? | What's in the corpus? | Where are the files? | **What's incomplete?** |
| **Docs indexed** | 71k+ | 19,154 | House Oversight | 69k chunks | 14,674 | 51k+ | ~20k pages + DOJ + FBI | Consumes DugganUSA API |
| **Entities** | — | 47 | 15k+ triples | 31 | 30+ | 86k | — | **164 (typed, curated)** |
| **Entity method** | API search results | pdfplumber + regex | Claude AI + dedup | Ollama embeddings | OWL autonomous | NLP pipeline | OCR text | **Human-authored CUE schemas** |
| **Analysis** | Preset visualizations | Co-occurrence | Cluster filtering | Embedding clusters, RAG | Legal framework | Full-text search | — | **Sole connectors, exposure cascades, evidence chains, BFS, structural analysis, NetworkX (betweenness, PageRank, community detection, k-core)** |
| **Completeness enforcement** | — | — | — | — | — | — | — | **CUE type constraints** |
| **External ID reconciliation** | — | — | — | — | — | — | — | **115/164 Wikidata QIDs** |
| **Tech** | Custom backend | Python + vis-network | React + Claude + SQLite | Python + Plotly + Ollama | Vanilla JS + D3 | React + Express + SQLite | CSV + GDrive | **CUE + Python/NetworkX + D3 (static, zero backend)** |

### Complementary, not competing

This project consumes DugganUSA's API (via `scripts/discover.py`) to get corpus mention counts for each entity. Layer 1–3 projects tell you what's *in* the documents. This project adds typed modeling on top — enforcing completeness requirements that surface what's still incomplete. It depends on those layers, not replaces them.

See the [full interactive comparison](https://unify-graph.github.io/unify-graph/compare.html) on the project site (source: [`site/compare.html`](site/compare.html)).

## Build & run

Requires [CUE](https://cuelang.org/docs/install/) and Python 3 (for NetworkX analysis).

```bash
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt   # one-time setup
./build.sh                              # validate + export + NetworkX analysis
python3 -m http.server -d site 8080     # serve locally
```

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
.venv/bin/python3 scripts/duggan_sweep.py         # → scripts/duggan_sweep_results.json

./build.sh && git diff --stat
```

`scripts/epstein_archive_sweep.py` reads a frozen Wayback capture from 2026-02-15. epsteininvestigation.org was retired in late May 2026 and its data didn't move anywhere (see `docs/epstein-primary-sources-2026-research.md`), so the overlay won't change unless graph entities do.

### OpenSanctions (self-hosted yente)

`scripts/opensanctions_reconcile.py` matches entities against a local [yente](https://github.com/opensanctions/yente) instance. `deploy/yente/compose.yml` pins Elasticsearch 9.4.10 + yente 5.5.0 with the non-commercial `civic` manifest (no token). Ports bind to `127.0.0.1` only. Needs [`just`](https://github.com/casey/just), `podman-compose` and about 4 GB of RAM.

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
| `graph` | D3-ready node-link format with gap flags, bridge analysis, reciprocity |
| `insights` | Top bridges, research priorities, multi-flag entities, cluster connectivity |
| `analysis` | Hop distance (BFS), sole connectors, exposure cascades, evidence chains |
| `report` | Gap analysis — dangling connections, missing evidence, orphans, type inconsistencies |
| `networkx` | Betweenness, PageRank, eigenvector, community detection, k-core decomposition |
| `graph.toon` | TOON compact format — 87% smaller than graph.json, for LLM context |
| `propublica_enriched` | ProPublica 990 filings for foundations (EIN, revenue, assets, tax filings) |
| `wikidata_enriched` | Wikidata SPARQL data for matched entities (descriptions, properties) |
| `entities` / `flows` / `documents` | Raw data |

## Data sources

- DOJ EFTA Release documents (OCR corpus, 71k+ documents)
- [DugganUSA](https://analytics.dugganusa.com/epstein/) Epstein Files search API
- [Wikidata](https://www.wikidata.org/) entity reconciliation (115/164 QIDs) + SPARQL enrichment
- [ProPublica Nonprofit Explorer](https://projects.propublica.org/nonprofits/) IRS 990 filings for foundations
- Public court filings and reporting

## Structure

```
*.cue                  CUE source of truth
  vocab.cue            Schemas (#Entity, #Document, #Flow, #Event)
  validate.cue         10 validation checks, report export
  exports.cue          Graph/insights exports with CUE unification
  analysis.cue         BFS reachability, sole connectors, exposure cascades, structural analysis
  external_ids.cue     Wikidata QIDs for 115/164 entities (additive overlay)
  people.cue           Person entities
  organizations.cue    Organization entities
  financial_*.cue      Financial institution entities
  properties.cue       Property entities

scripts/               Analysis & enrichment
  analyze.py           NetworkX graph analysis (betweenness, PageRank, communities, k-core)
  toon_export.py       TOON compact export for LLM context (25KB vs 198KB)
  wikidata_reconcile.py  Batch Wikidata QID lookup, generates external_ids.cue
  wikidata_enrich.py   Wikidata SPARQL enrichment (descriptions, properties)
  propublica_enrich.py ProPublica 990 enrichment for foundations
  discover.py          DugganUSA API corpus sweep

site/                  Static visualization
  index.html           D3 force graph + inspector + 8 views + 3 color modes
  compare.html         Comparison page vs other Epstein projects
  data/*.json          Pre-computed exports (generated by build.sh)
  data/graph.toon      TOON compact format for LLM context windows
  data/context.jsonld  JSON-LD context for semantic web interoperability

build.sh               Validate + export + NetworkX pipeline
requirements.txt       Python deps (networkx, numpy, scipy)
```

## Contributing

Open data project. The CUE data model uses open structs (`...`) so new fields can be added without schema changes.

To add entities, evidence, or connections: edit the relevant `.cue` file and run `./build.sh`. CUE will tell you if your additions break referential integrity — and that's the point.
