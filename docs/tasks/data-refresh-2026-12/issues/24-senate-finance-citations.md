# 24 — Senate Finance citations

Type: task
Status: ready-for-agent
Blocked by: 09, 10, 13

Spec: [spec.md](../spec.md)

## What

ADR-006/008, SRC-016. Senate Finance Committee (Wyden) material, including the "Looking the Other Way" report (2026-08-04).

- Register the report(s) as `#Document` (doc_type `report`) and the EFTA/Treasury records they cite, where they can be addressed.
- Add evidence citations (`documentary`/`financial_record`) to the financial-institution entities they name (`financial_institutions.cue`). Where the report documents a money flow, cite it on the `flows`.
- Names the report gives that aren't in the graph go in Comments, not into candidates (ADR-006: evidence sources don't raise candidates).

## Done when

- Report registered; new citations resolve
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
