# 35 — Validate entities against the schema

Type: task
Status: done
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

## Comments

### 2026-12-09 — done

**Why nothing failed before.** Two reasons. The data was never unified with `#Network`. And `#Entity` ended in `...` ("Allow extension for entity-specific fields"), so even applying it would have let every unknown field through.

**Schema applied.** `validate.cue` section 0 adds a hidden `_network: #Network & {entities, documents, flows, events}`. It is hidden on purpose: most entities leave out `id` and `#Network` fills it in from the key, so applying the pattern to `entities` directly (the ticket's first suggestion) would have added `id` to the export. `cue vet ./...` evaluates hidden fields, so this checks every entity file and overlay.

**What the stricter check turned up.** One class of fix. Closing `#Entity` (dropping the `...`) showed five real fields the schema didn't declare:

| Field | Entities | Where it comes from |
|---|---|---|
| `documented` | 135 | derived in `validate.cue`, ADR-007 |
| `nationality` | 132 | `wikidata_bio.cue` |
| `birth_date` | 74 | `wikidata_bio.cue` |
| `founding_date` | 25 | `wikidata_bio.cue` |
| `death_date` | 9 | `wikidata_bio.cue` |

They are now declared, with dates typed by a new `#Date` (ISO 8601 at year, month or day precision; every current value already matches). No data changed. `@type`, `cluster`, `connections`, `evidence`, `external_ids`, documents, flows and events already conformed.

**`.kb` `#Source` gap.** The gap was real. Without `status`, `if status == "defunct"` can't resolve, and under kb-vet's `-c=false` the closedness check was skipped along with it: an unknown or misspelt field passed. `status!` (required) does not help, because a missing required field is itself an incomplete error, which `-c=false` ignores. `status: *"active" | "defunct"` fixes it. Every source already sets `status`, so the `.kb` export is identical.

**Negatives.** `scripts/test_schema.py` runs as `just schema-test`, which is wired into `just check` and the Forgejo workflow. It copies the package to a temp dir, plants one mistake, and expects `cue vet` to fail with the matching error:
- the ticket's four: wrong `id`, unknown `@type`, unknown field, misspelt field;
- also a misspelt overlay key (`external_ids.wikidat`) and a non-ISO date;
- for `.kb`: an unknown field without `status`, and a misspelt field with it;
- positive controls for both packages.

Against main's schema, all 6 entity negatives were accepted, as they should be if the tests are honest. With the change, all 10 tests pass.

**Checks.**
- `cue export .` before and after: identical, compared key-sorted.
- `.kb` export: identical.
- `just check` passes: vet, kb-vet, build, check-counts (0 mismatches), docs-test, schema-test, hooks-test.

**Left open.** `#Document`, `#Flow` and `#Event` still end in `...` (vocab.cue). They are now applied to the real data through `_network`, so their declared fields are type-checked, but unknown fields still pass. Closing them is the same exercise; this ticket was scoped to entities.
