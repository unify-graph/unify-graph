# 13 — DugganUSA document backfill

Type: task
Status: ready-for-agent
Blocked by: 10

Spec: [spec.md](../spec.md)

## What

ADR-005: evidence must resolve. Backfill `#Document` stubs for every DugganUSA citation.

- Change `scripts/duggan_sweep.py` to also write `documents_generated.cue` (package `creeps`, generated header, keys sorted). Each EFTA ID gets `description` (from the Duggan record), `doc_type` (mapped from the citation's strength value where it is a doc type, else `"efta_release"`), `source: "DOJ EFTA via DugganUSA"`, and `mentions`.
- Stubs must unify with hand entries in `documents.cue`, so don't set fields that conflict.
- Generate from the existing `duggan_evidence.cue` without a network call if the sweep can't reach the API (offline mode).
- Record the `undocumented_entities` count before and after in Comments (needs 12 for the after number, or compute ad hoc).

## Done when

- Dangling DugganUSA citations = 0
- `documents_generated.cue` regenerates byte-identically on a second run
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
