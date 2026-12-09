# 23 — SEC EDGAR overlay

Type: task
Status: ready-for-agent
Blocked by: 09, 10

Spec: [spec.md](../spec.md)

## What

ADR-006, SRC-019. SEC EDGAR CIK overlay for organisations in the graph.

- Match organisations (name + aliases) against EDGAR company tickers/CIK JSON, then write `sec_ids.cue` with `external_ids.sec_cik`.
- Confirm fuzzy matches by hand and list them in Comments.
- Evidence (specific filings) is optional in this ticket. If added, register them as `#Document` with doc_type `financial_record`.
- The SEC requires a descriptive User-Agent. Use a generic project contact, never a personal email.

## Done when

- `sec_ids.cue` generated; match list in Comments
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
