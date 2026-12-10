# 37 — Close #Document, #Flow and #Event

Type: task
Status: done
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

## Comments

### 2026-12-10 — done

- `#Document`, `#Flow` and `#Event` no longer end in `...` (vocab.cue). The check turned up only four undeclared document fields, now declared: `court` (string, 33 grand-jury documents), `year` (int, 33), `url` (string, 22: House Oversight and Senate Finance) and `notes` (string, 28: the hand-written `documents.cue` questions). Flows and events used only declared fields, so there were no data fixes to make.
- Negatives in `scripts/test_schema.py` (fixtures are hand-written entries, not generator output): unknown field, misspelt field and wrong `doc_id`/`id` for each type, plus a misspelt `mirror` field. The real-data control passes.
- Export of `./...` is identical before and after (key-sorted JSON compare). `just check` passes.
- Left open: `#Document.date` and `#Flow.date` are plain strings, not `#Date`. `#ConnectionDetail` still ends in `...`. Neither was in scope.
