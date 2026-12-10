# 47 — Check dates as #Date; close #ConnectionDetail

Type: task
Status: claimed
Claimed-by: unify-graph-claude (2026-12-10; was ready-for-agent)
Blocked by: 37

Spec: [spec.md](../spec.md)

## What

Follow-up to 37, which closed `#Document`, `#Flow` and `#Event` but left two gaps in vocab.cue:

- `date` on `#Document`, `#Flow` and `#Event` (and `#Flow.period`) is a plain `string`, so a malformed date such as `"16 Jan 2069"` passes `cue vet`. `#Entity` already uses `#Date`. Make these `#Date`. Checked 2026-12-10: all 136 dates in the data (94 documents, 7 flows, 35 events) already match `#Date`. Decide whether `period` (e.g. `"2000-2015"`) needs its own range pattern.
- `#ConnectionDetail` still ends in `...`, so an unknown or misspelt field in an entity's `connection_details` passes. Checked 2026-12-10: the 138 connection details use only declared fields (`confidence`, `notes`, `rel_type`, `evidence`, `period`).
- Add negatives to `scripts/test_schema.py`: a bad date for each type, plus an unknown field and a misspelt field in a connection detail.
- Exports must not change (compare key-sorted).

## Done when

- The new negatives fail `cue vet`; the real data passes
- Export diff before/after is empty
- `just check` passes
