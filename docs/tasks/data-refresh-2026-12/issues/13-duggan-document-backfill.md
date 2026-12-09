# 13 — DugganUSA document backfill

Type: task
Status: done
Blocked by: 10

Spec: [spec.md](../spec.md)

## What

ADR-005: evidence must resolve. Backfill `#Document` stubs for every DugganUSA citation.

- Change `scripts/duggan_sweep.py` to also write `documents_generated.cue` (package `creeps`, generated header, keys sorted). Each EFTA ID gets `description` (from the Duggan record), `doc_type` (the strength value where it is also a `#Document.doc_type`: `email`, `flight_log`, `court_filing`, `financial_record`, `photograph`, `text_message`; else `"efta_release"`), `source: "DOJ EFTA via DugganUSA"`, and `mentions`.
- Stubs must unify with hand entries in `documents.cue`, so don't set fields that conflict.
- Generate from the existing `duggan_evidence.cue` without a network call if the sweep can't reach the API (offline mode). Offline, `description` is generic ("EFTA document cited by DugganUSA"); `duggan_evidence.cue` holds only IDs and strength values.
- Record the `undocumented_entities` count before and after in Comments (needs 12 for the after number, or compute ad hoc).

## Done when

- Dangling DugganUSA citations = 0
- `documents_generated.cue` regenerates byte-identically on a second run
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

**2026-12-09**: `scripts/duggan_sweep.py` now writes `documents_generated.cue`, either after the online sweep or alone with `--offline`. Generated in offline mode from `duggan_evidence.cue`, which cites 284 EFTA IDs:

- 282 new stubs. 123 take their `doc_type` from a matching strength; the rest are `efta_release`. If the entities citing an ID disagree on a doc-type strength, the stub falls back to `efta_release`.
- 2 IDs are already registered by hand (EFTA00020515, EFTA02730996). Their stubs carry only `mentions`, so the hand entry's `doc_type`, `source` and `description` stay authoritative.

The EFTA citations in other files (people.cue, organizations.cue, flows.cue) all point at hand-registered documents, so the generator reads only `duggan_evidence.cue`.

| Metric | Before | After |
|---|---|---|
| dangling_evidence | 311 | 0 |
| undocumented_entities | 112 | 3 (no evidence at all) |
| total_documents | 26 | 308 |
| dangling_doc_mentions | 0 | 0 |

A second offline run is byte-identical (`cmp`), and `cue fmt` leaves the output unchanged. `cue vet ./...`, `.kb` `cue vet -c=false .` and `./build.sh` pass. Note: "documented" now mostly means "cited by DugganUSA". The stubs are not checked against document content.
