# 12 — Derived documented flag

Type: task
Status: ready-for-agent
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
