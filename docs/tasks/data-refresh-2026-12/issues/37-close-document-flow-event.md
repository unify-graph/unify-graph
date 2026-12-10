# 37 — Close #Document, #Flow and #Event

Type: task
Status: claimed
Claimed-by: unify-graph-claude (2026-12-10; was ready-for-agent)
Blocked by: 35

Spec: [spec.md](../spec.md)

## What

Ticket 35 closed `#Entity` and applied `#Network` to the real data (hidden `_network` in `validate.cue`). `#Document`, `#Flow` and `#Event` still end in `...` (vocab.cue), so their declared fields are type-checked, but an unknown or misspelt field in a document, flow or event still passes `cue vet`. There are 453 documents, written by several generators (`_docs.py` registry, Duggan, House Oversight, grand jury, DOJ rescan), so the stricter check may turn up more than ticket 35 did.

- Drop the `...` from each, and declare whatever fields the real data carries.
- Fix what the check turns up, one commit per class of fix.
- Add negatives to `scripts/test_schema.py` (unknown field and misspelt field per type, wrong `doc_id`/`id`).
- Exports must not change (compare key-sorted).

## Done when

- The new negatives fail `cue vet`; the real data passes
- Export diff before/after is empty
- `just check` passes
