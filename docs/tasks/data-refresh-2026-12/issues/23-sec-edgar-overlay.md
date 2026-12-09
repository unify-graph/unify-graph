# 23 — SEC EDGAR overlay

Type: task
Status: needs-info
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

## Comments

### 2026-12-09 — blocked

SEC returned 403 ("Request Rate Threshold Exceeded") to `User-Agent: unify-graph research (contact via project repo)`. SEC expects the form "Name email@domain". Nothing was committed.

Options:
- **(recommended)** Take CIKs from Wikidata P5531 (CC0) through the QIDs we already hold. No SEC call, no email.
- A role or project email for the User-Agent.
- Download `company_tickers.json` by hand into the cache.

Notes:
- 34 Organization entities.
- `company_tickers.json` lists only currently listed companies, so Bear Stearns, Credit Suisse and pre-2021 Victoria's Secret are absent.
- Apollo has two CIKs (the pre-2022 LLC and the current Inc.); a human picks one.
- Generic names such as "Southern Trust" need a human check.
