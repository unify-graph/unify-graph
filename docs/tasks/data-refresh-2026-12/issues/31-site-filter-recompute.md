# 31 — Site filter recompute

Type: task
Status: ready-for-agent
Blocked by: 14

Spec: [spec.md](../spec.md)

## What

Keep the "Show undocumented" switch (ADR-007). 135/135 are documented now, but promotions under ticket 18 can add undocumented entities. Decided 2026-12-09: no recompute.

- Say so in the UI:
  - next to the switch, and in the sole-connector, cascade, structural and chord intros: "Counts and analysis use the full graph; the switch only hides entities";
  - the header "documented X/Y" stays full-graph.
- Inspector: when the switch hides the selected entity, close the panel, or show it with a "hidden by Show undocumented" note and no stale data. It must refresh on toggle.
- While `undocumented_entities.count == 0`:
  - disable the checkbox;
  - label it "Show undocumented (0)";
  - keep the hash handling, so `#undocumented=hide` still loads without errors.
- Out of scope: recomputing analysis on the visible subgraph, and a "reviewed" state (separate ADR if wanted).

## Done when

- Toggling with an entity selected leaves no stale panel. Playwright: no JS errors in any view in either state, with a temporarily undocumented fixture as well as the real data
- Caveat text is visible in the listed views
- `just check` passes

## Comments

**2026-12-09 decision (human):** option A (keep the switch, add the full-graph caveat, fix the stale panel, disable at 0). Rejected: recompute (duplicates analysis.cue/analyze.py), drop (needs an ADR-007 amendment), "reviewed" filter (no such state; would need its own ADR).
