# 16 — Epstein Exposed v2 export

Type: task
Status: ready-for-agent
Blocked by: 11

Spec: [spec.md](../spec.md)

## What

ADR-008: move `scripts/epstein_exposed_sweep.py` from the undocumented v1 API to the anonymous v2 `/api/v2/export/persons` CSV (≈1,850 persons). Respect the 100 requests/hour limit. Cache the export under a gitignored path with its fetch date.

- Write the overlay to `epstein_exposed_ids.cue` directly (with a `--stdout` flag for diffing). Stop writing to stdout only (ADR-006 onboarding item 4).
- Emit ADR-001 provenance (source, fetch time, row count).
- Expose the full person list to the candidate sweep (ticket 17), via the cached CSV or a function.

## Done when

- Overlay regenerated from v2; match count recorded in Comments and ≥ the 82 from ticket 01
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
