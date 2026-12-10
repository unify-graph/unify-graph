# 51 — Promotion review, batch 2

Type: task
Status: claimed
Claimed-by: mth-remote-session (2026-12-10; was ready-for-human)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Second human review of `cue export .kb -e candidateQueue` (≤ 20), same rules as ticket 18 (ADR-004 as amended by ADR-007, ADR-011, ADR-012, ADR-013). The queue now ranks candidates with a strong extraction (any source other than the Epstein Exposed feed and `doc:doj_ocr`) first; `weak_only` marks the rest. The 6 candidates ticket 18 left pending will reappear near the top: decide them again or note why they stay pending.

An agent prepares a review sheet outside the repo (names stay local): per candidate the sources with document IDs, a one-line identity from registered documents only, namesake risk, proposed links to existing entities with the backing document, cluster/type, and a recommendation. For `doc:doj_ocr`-only corroboration, say so and treat it as weak (ADR-013). The decision stays human.

For each candidate: promote (entity, links in `connection_details` with confidence and document, `promoted` + `promoted_as` + `public_basis: "human_verified"`), reject or exclude (one-line reason), or leave pending (what is missing).

## Done when

- Every queue item decided or explicitly left pending with a reason
- Promoted entities pass `cue vet` and appear in the graph view
- The privacy scan passes (no hashed name of a non-promoted candidate in a tracked file)
- `just check` passes
