# 18 — First promotion review

Type: task
Status: ready-for-human
Blocked by: 12, 17

Spec: [spec.md](../spec.md)

## What

Human review of `cue export .kb -e candidateQueue` (≤ 20), under ADR-004 as amended by ADR-007.

For each candidate:
- **Promote:** add the entity to `people.cue`/`organizations.cue` with cluster, aliases, `external_ids`, and ≥ 1 connection to an existing entity. Put the connection in `connection_details` with `confidence: "low"` unless a registered document backs it. Set the candidate to `promoted`, with `promoted_as`.
- **Reject or exclude:** set the status with a one-line reason.

Also go through undocumented entities first (ADR-007): keep each one, or demote it back to candidate with a reason.

An agent can prepare a review sheet per candidate (sources, counts, a proposed connection with a document ID) to speed this up; the decision stays human.

## Done when

- Queue empty or every item decided
- Promoted entities pass `cue vet` and appear in the graph view
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
