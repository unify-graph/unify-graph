# 03 — Decide the intake policy

Type: grilling
Status: ready-for-human
Blocked by: 01, 02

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

Decisions recorded as ADRs in `docs/adr/` and terms in `GLOSSARY.md`.

## Facts gathered before grilling (2026-12-09)

See 01 Comments for the detail.

- Candidate pool: ~1,528 unmatched rhowardstone entries + 1,764 unmatched Epstein Exposed persons. Overlap not measured; the strongest candidates appear in both ([withheld candidate], Larry Visoski).
- Raw pools include surname-only duplicates of existing entities, so any promotion rule needs a dedup step first.
- `#Entity` has no `aliases` field; 3–4 existing entities fail to match only because of naming (ken_starr, pam_bondi, eva_dubin, prince_andrew).

## Extra decisions surfaced

- Add `aliases: [...string]` to `#Entity` (schema change in `vocab.cue`) and teach the sweeps to use it?
- Is "appears in ≥ 2 independent sources" the promotion bar, or document count, or flight count?
- What happens to a dead source (epsteininvestigation.org API): keep `epstein_archive_ids.cue` frozen as-is, or drop it?
