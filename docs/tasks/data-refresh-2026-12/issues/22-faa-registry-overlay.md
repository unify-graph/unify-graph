# 22 — FAA registry overlay

Type: task
Status: ready-for-agent
Blocked by: 09, 10

Spec: [spec.md](../spec.md)

## What

ADR-006, SRC-018. FAA releasable aircraft registry (bulk ZIP).

- Add `external_ids.faa` (N-number) for `Aircraft` entities (today: `lolita_express` in `properties.cue`; confirm its N-number(s), e.g. N908JE).
- Register the registration/deregistration records as `#Document`s (doc_type `registry_record`, new in ticket 10; id `FAA-<N-number>-<date>`) and cite them as evidence on the aircraft entity and on registered-owner entities in the graph.
- Never raises candidates: owners not in the graph are only listed in Comments.

## Done when

- Aircraft entities carry N-numbers and at least one FAA document each
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
