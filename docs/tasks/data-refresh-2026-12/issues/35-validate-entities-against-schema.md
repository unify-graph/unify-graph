# 35 — Validate entities against the schema

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

The CUE v0.18.0 review (2026-12-09) found that the real entity data is never unified with `#Network` or `#Entity`. An entity in `people.cue` with a wrong `id`, a bogus `@type` or an unknown field passes `cue vet ./...`. The schema only bites when `#Network` is applied directly, as the negative probes did.

- Apply the schema to the real data at the package root (e.g. `entities: [K=string]: #Entity & {id: K}` or `#Network & {entities: entities}`, whichever the current layout allows), so `cue vet ./...` checks every entity file and overlay.
- Fix whatever the stricter check turns up, one commit per class of fix.
- Add negative tests (wrong `id`, unknown `@type`, unknown field, misspelt field) that must fail `cue vet`, wired into `just check`, in the style of the existing negatives.
- Check the `#Source` gap the same review found in `.kb/sources.cue` (a `#Source` without `status` lets an unknown field through under `-c=false`), and close it if it can be done without breaking `.kb` vet.
- Exports must not change (compare key-sorted; CUE field order is not preserved).

## Done when

- The four negatives fail `cue vet`; the real data passes
- Export diff before/after is empty
- `just check` passes
