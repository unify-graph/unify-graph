# 25 — CourtListener re-sweep

Type: task
Status: ready-for-agent
Blocked by: 09, 13

Spec: [spec.md](../spec.md)

## What

ADR-006/008, SRC-011, SRC-013, SRC-014.

- **Token:** the file exists (mode 600, `COURTLISTENER_TOKEN` set; checked 2026-12-09). read `COURTLISTENER_TOKEN` from the environment and fail with a clear message if it's missing. Add a `just courtlistener` recipe that sources `a local env file outside the repo` (outside the repo, chmod 600). Never log the token.
- Re-sweep existing dockets. Add the 2026 cases: Phang v. Blanche, New Mexico v. DOJ, Doe v. FirstBank PR, Black v. House Oversight; Doe v. US 9:08-cv-80736 (SRC-013); Maxwell's appeal and habeas, denied Aug 2026 (SRC-014).
- Write `courtlistener_ids.cue` (docket IDs on entities that are parties) and register the key filings as `#Document` (doc_type `court_filing`) with evidence citations.
- Parties not in the graph go in Comments only.

## Done when

- New dockets linked; filings registered; the sweep runs via `just courtlistener`
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
