# 03 — Decide the intake policy

Type: grilling
Status: done
Blocked by: —

## Command (same session as 04 — do not clear between them)

```text
/grill-with-docs Incorporate the new sources in .kb/sources.cue plus the research file into the graph. Decide: the promotion rule from candidate to #Entity (rhowardstone's ~390 non-modeled entities), evidence vs ID-overlay vs new-entity per source, how SRC-005/006 get ingested, and what stays out of the 132-entity curated scope.
```

## Decisions needed

- Promotion rule: candidate → `#Entity`
- Per source: new entities / evidence citations / ID overlay only
- Ingest shape for SRC-005 and SRC-006
- Explicit out-of-scope list

## Done when

Decisions recorded as ADRs in `.kb/decisions.cue` (the repo's existing typed ADR store, `core.#Decision`) and terms in `GLOSSARY.md`.

## Facts gathered before grilling (2026-12-09)

See 01 Comments for the detail.

- Candidate pool: ~1,528 unmatched rhowardstone entries + 1,764 unmatched Epstein Exposed persons. Overlap not measured; the strongest candidates appear in both ([withheld candidate], Larry Visoski).
- Raw pools include surname-only duplicates of existing entities, so any promotion rule needs a dedup step first.
- `#Entity` has no `aliases` field; 3–4 existing entities fail to match only because of naming (ken_starr, pam_bondi, eva_dubin, prince_andrew).

## Extra decisions surfaced

- Add `aliases: [...string]` to `#Entity` (schema change in `vocab.cue`) and teach the sweeps to use it?
- Is "appears in ≥ 2 independent sources" the promotion bar, or document count, or flight count?
- What happens to a dead source (epsteininvestigation.org API): keep `epstein_archive_ids.cue` frozen as-is, or drop it?

## Answer

Grilled 2026-12-09. Read the decisions in `.kb/decisions.cue`:

| ADR | Decides |
|---|---|
| ADR-004 | Promotion rule: dedup on name + aliases, ≥ 2 independent extractions, ≥ 1 connection to an existing entity, human approval. Lists the excluded classes. Adds `aliases` to `#Entity`. Replaces ADR-002's 100+-mentions clause and its ~150 ceiling. |
| ADR-005 | Source roles (ID overlay / evidence / candidate feed). Evidence must resolve to a registered `#Document`, so sweeps emit stubs. External connections are staged at confidence low. Defunct sources are frozen. |
| ADR-006 | Source onboarding checklist, `.kb/candidates.cue` lifecycle (pending/promoted/rejected/excluded, suppression persists), review cap of 20 per refresh. Only candidate feeds raise candidates. New mirror role. Roles for SRC-012..021 and OpenCorporates. |
| ADR-007 | ADR-004 rule 3 relaxed: undocumented entities are allowed. `documented` is derived, visible and filterable (default show all). No automatic demotion. Baseline: 112/135 undocumented. |
| ADR-008 | SRC-005 ingest: `#Document` per item, keyed by Bates ID or slug. SRC-006 becomes a doc_type tag on SRC-001. rhowardstone (CC BY-NC-SA): IDs and names only, no connections. Exposed moves to v2 export. SRC-022 doj-rescan mirror. Four human-nominated candidates. |

Terms: `GLOSSARY.md`. Research: `docs/new-releases-2026-12-research.md`, plus the peer note `docs/epstein-primary-sources-2026-research.md` on branch `worktree-agent-a0085b509e89a305f`.

Merge order: `worktree-epstein-source-catalog` (SRC-012..021) first, then this branch.

