# 12 — Derived documented flag

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

ADR-007. In CUE, not Python:

- Compute per entity `documented: bool`: true if at least one `evidence` key resolves to `documents`.
- Export it with each entity (`entities.json`, `graph.json` nodes).
- Add `undocumented_entities` to the report as a gap section (count + list), next to `missing_evidence`. It must not fail `cue vet`.
- Baseline on 2026-12-09: 112/135 undocumented, 3 with no evidence at all. Record the number after implementation in Comments.

## Done when

- `documented` present on every exported entity; report section present
- Never hand-set: no `documented:` field in people.cue/organizations.cue
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — implemented

- `validate.cue` § 2b computes `_documented` (entity → bool: any `evidence` key in `_documentIDs`) once, and attaches it to every entity via the pattern `entities: [Name=string]: documented: _documented[Name]`. So `cue export -e entities` (entities.json) carries `documented` on all 135 entities, and a hand-set value that disagrees fails `cue vet` with a conflict (tested with a temporary file, then removed). No `documented:` in people.cue/organizations.cue; vocab.cue untouched.
- `exports.cue` graph nodes get `documented: _documented[_ename]` (135/135 nodes).
- Report: new `undocumented_entities` section next to `missing_evidence` (`count`, `no_evidence`, `details` with entity, name, cluster, evidence_count), plus `summary.undocumented_entities`. Gap only, no vet failure.
- Numbers after implementation: 112/135 undocumented (23 documented), 3 with no evidence at all, unchanged from the baseline as expected (no documents were added).
- `cue vet ./...`, `./build.sh` (CUE part; `.venv` absent so the NetworkX/TOON/FtM steps were skipped), and `.kb` `cue vet -c=false .` pass.
