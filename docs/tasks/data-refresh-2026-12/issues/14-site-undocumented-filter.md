# 14 — Site undocumented filter

Type: task
Status: ready-for-agent
Blocked by: 12, 13

Spec: [spec.md](../spec.md)

## What

ADR-007, on the site (`site/index.html`).

- Every view that draws entities (graph, bridges, cascade, scatter, chord, structural, radial, evidence, map, timeline) draws `documented: false` distinctly: dashed outline and reduced opacity, plus a legend entry.
- The entity panel says "No registered document yet" for undocumented entities.
- One global toggle in the header, "Show undocumented", default **on** (show all). It persists in the URL hash and applies to every view.
- The Gap Dashboard gets an "Undocumented" card driven by the report section from ticket 12.

## Done when

- Toggle works in every view; default shows all; screenshot of graph view in both states attached under Comments
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09

`site/index.html:199` still says evidence coverage is "intentionally low (11.4%)". `report.summary.evidence_coverage_pct` is now 97.8, but it counts any evidence key, including dangling ones. Replace that text with the documented share from ticket 12 (23/135 at baseline), and explain the difference between cited and documented.
