# 27 — Oversight estate load file

Type: task
Status: needs-triage
Blocked by: 19

Spec: [spec.md](../spec.md)

## What

Ticket 19 registered only the House Oversight transcripts, the majority report and the one Bates range the report cites. The 2025 estate batches' load-file CSV (e.g. `HOUSE_OVERSIGHT_009.csv`, about 2,900 rows; custodian and email from/to, no name index) was not ingested.

Decide the scope first: register every Bates item (thousands of stubs), or only items whose metadata names a graph entity. Then extend `scripts/house_oversight_sweep.py`. Source location: see ticket 19 Comments and both research notes.

## Done when

- `just check` passes
