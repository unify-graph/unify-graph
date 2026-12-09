# 28 — Document registry single source

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Several sweeps now register `#Document` stubs in their own files (`documents_generated.cue`, `house_oversight_documents.cue`, `faa_documents.cue`, `grand_jury_documents.cue`, …), but `duggan_sweep.py` checks only `documents.cue` for IDs that are already registered. If DugganUSA later cites one of the 58 EFTA IDs that ticket 19 registered, the two stubs' `description`/`source` conflict and `cue vet` fails.

Add a shared helper (e.g. in `scripts/_match.py` or a new `scripts/_docs.py`) that loads every registered document ID via `cue export -e documents`. Make every generator skip or only add `mentions` for IDs another file owns. Add a test that runs two generators on an overlapping ID.

## Done when

- `just check` passes
