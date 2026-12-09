# 15 — Candidate record

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

ADR-006. Create `.kb/candidates.cue` (package `kb`) with the `#Candidate` schema from the spec.

- `reason` is required unless status is `pending`; enforce it in CUE.
- Seed it with the four human nominations from Oversight transcripts (ADR-008): Ted Waitt, Doug Band, Hillary Clinton, Tova Noel. Use `nominated_by: "human"`, `status: "pending"`, and set `extractions` to whatever is known: Exposed slug, rhowardstone slug, Duggan EFTA ID.
- Add a `kb` export view `candidateQueue`: pending candidates sorted by number of extractions (descending), then doc_count, capped at 20, human nominations included.

## Done when

- `cue export .kb -e candidateQueue` lists the four nominations
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
