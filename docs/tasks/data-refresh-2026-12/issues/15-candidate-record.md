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

## Pending decisions (2026-12-09)

Don't implement until these are settled under ticket 03 Comments:

1. **Privacy of excluded records:** this repo pushes to GitHub and Pages. Should `excluded` records for victims and minors live in a gitignored local file, or be stored only under a non-reversible key?
2. **rhowardstone v6 is leads-only** (reported by the source-catalog session as a user decision): can v6 names still count as an extraction toward ADR-004 rule 2, or only as a lead?

## Resolved (2026-12-09, ADR-009)

1. Protected exclusions (victims not publicly self-identified, minors) are committed only as a salted hash. The name and salt go in a gitignored local file; add it to `.gitignore`.
2. rhowardstone v6 is a **lead**, not an extraction. Record it in a `leads` field, not in `extractions`, and don't count it toward ADR-004 rule 2.
