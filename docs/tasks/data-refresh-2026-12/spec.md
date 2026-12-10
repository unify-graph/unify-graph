# Spec — December 2026 data refresh: intake policy implementation

Status: accepted (2026-12-09)
Decisions: ADR-004..008 in `.kb/decisions.cue` · Terms: `GLOSSARY.md` · Research: `docs/new-releases-2026-12-research.md`

## Problem

The graph has 135 curated entities. External sources now hold thousands of names we don't model, a growing set of addressable documents, and some changed terms. Until now intake was decided per script. Evidence citations mostly point at unregistered documents: 112/135 entities have no citation that resolves. There is no record of which names were reviewed, rejected or excluded.

## Goal

Make intake rule-driven and repeatable:

1. Every source has a declared role (ID overlay, evidence, candidate feed, mirror), a status and a licence.
2. Sweeps match on name + aliases, and evidence sweeps register the documents they cite.
3. Candidate feeds produce a persistent, ranked candidate record. A human promotes at most 20 candidates per refresh under the promotion rule.
4. Whether an entity is documented is derived, exported, and visible and filterable on the site.
5. House Oversight releases and the grand jury transcripts enter as registered documents.

## Non-goals

- Ingesting candidate pools wholesale (REJ-001 stands).
- Publishing anything derived from non-commercial sources (rhowardstone v6, OpenSanctions) beyond bare IDs (ADR-008, ADR-009). Internal use is fine.
- Storing document full text.
- Automatic promotion or demotion of entities.
- Sources deferred from this batch: SRC-012 Palm Beach Clerk (blocks automated clients), SRC-015 DOJ OPR/OIG, SRC-017 USVI probate, SRC-020 MuckRock, OpenCorporates. Each gets a ticket in a later refresh.

## Design

### Schema (`vocab.cue`)

- `#Entity.aliases?: [...string]`
- `#Entity.external_ids` gains `faa?` (N-number) and `sec_cik?`
- `#Document.doc_type` gains `"report"`, `"grand_jury_transcript"` and `"registry_record"`
- `#Document` gains optional `mirror?: {url?: string, snapshot?: string, sha256?: string, removed_from_origin?: bool}`
- `#DataSource` gains values for each newly onboarded source (`faa`, `sec_edgar`, `senate_finance`, `doj_rescan`)

### Derived documentation state (`validate.cue` / `exports.cue`)

- An entity is **documented** when at least one `evidence` key resolves to `documents`.
- It is exported per entity in `entities.json`/`graph.json` as `documented: bool`.
- The report gains an `undocumented_entities` gap section. It is a gap, not a `cue vet` failure.

### Generated documents

Sweeps that cite documents write `#Document` stubs to `documents_generated.cue` (package `creeps`, generated header, deterministic order). Hand-written `documents.cue` stays authoritative. When an ID appears in both, unification must succeed, so stubs carry only fields the hand entry is compatible with.

### Source registry (`.kb/sources.cue`)

Each entry gains `role: [...("id_overlay"|"evidence"|"candidate_feed"|"mirror")]`, `status: "active"|"defunct"`, `licence: string` and `attribution?: string`. These are local extensions over `ext.#SourceFile` (wrap it if it is closed). Roles follow ADR-005/006/008.

### Candidates (`.kb/candidates.cue`, package `kb`)

```cue
#Candidate: {
	key:           string           // normalised name
	name:          string
	status:        "pending" | "promoted" | "rejected" | "excluded"
	reason?:       string           // required unless pending
	nominated_by:  "sweep" | "human"
	extractions:   {[source=string]: string}   // source → that source's ID/slug
	leads?:        {[source=string]: string}   // NC sources (rhowardstone v6): internal only, not counted (ADR-009)
	key_hash?:     string           // protected exclusions: salted hash only; name/salt in a gitignored local file
	doc_count?:    int
	flight_count?: int
	proposed_connection?: {to: string, document?: string}
	promoted_as?:  string           // entity id once promoted
	last_seen:     string           // date of the last sweep that saw it and changed it (ticket 83)
}
```

The candidate sweep (rhowardstone + Epstein Exposed v2, with DugganUSA as corroboration) works in this order:

1. Normalise names.
2. Drop matches on existing names/aliases and surname-only names.
3. Merge candidates across sources.
4. Keep any `rejected`/`excluded` record unless a new extraction or document has appeared.
5. Rank by number of independent extractions, then by doc count.

It writes `candidates.cue` deterministically.

### Site

- Undocumented entities are drawn distinctly (dashed outline, reduced opacity) in every view that draws entities.
- The entity panel shows "No registered document yet".
- A global filter toggles them: **show all** by default, or hide undocumented.

## Ticket order

The DugganUSA backfill (13) lands before the site filter (14), so the filter ships on a mostly-documented graph. Merge the source catalog (08) before any registry work.

| # | Ticket | Blocked by |
|---|--------|-----------|
| 08 | Merge the source catalog branch | — |
| 09 | Source registry: roles, status, licence, SRC-022 | 08 |
| 10 | Schema additions in `vocab.cue` | — |
| 11 | Aliases + alias-aware matching in sweeps | 10 |
| 12 | Derived `documented` flag + report gap | — |
| 13 | DugganUSA `#Document` backfill | 10 |
| 14 | Site: undocumented styling + filter | 12, 13 |
| 15 | `#Candidate` schema + `candidates.cue` + 4 human nominations | — |
| 16 | Epstein Exposed sweep → v2 export | 11 |
| 17 | Candidate sweep (rhowardstone + Exposed + Duggan) | 11, 15, 16 |
| 18 | First promotion review (≤ 20) | 12, 17 |
| 19 | House Oversight sweep (SRC-005) | 10, 11, 13 |
| 20 | Grand jury transcript list (SRC-006) | 10, 13 |
| 21 | doj-rescan mirror (SRC-022) | 09, 10, 13 |
| 22 | FAA registry overlay (SRC-018) | 09, 10 |
| 23 | SEC EDGAR CIK overlay (SRC-019) | 09, 10 |
| 24 | Senate Finance / Wyden citations (SRC-016) | 09, 10, 13 |
| 25 | CourtListener re-sweep + new cases (SRC-011/013/014) | 09, 13 |

Every ticket is done only when `cue vet ./...` and `./build.sh` pass, and `.kb` passes `cue vet -c=false .`.
