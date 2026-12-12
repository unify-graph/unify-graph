# 103 — Site polish left by the sweep: graph keyboard focus, timeline strip, Geo Map overlap, Cluster Map

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Site items the front end and analysis sweep left open (`docs/tasks/frontend-analysis-sweep-2026-12/README.md`, "Still open", items 7 to 10):

1. Force-graph nodes cannot take keyboard focus; the Gap Dashboard table is the keyboard route. Check whether `site/js/a11y.js` now covers them; if not, add focus and Enter-to-select on nodes.
2. The documents-per-year strip on the timeline has its own year axis and does not line up with the bars under it.
3. Co-located places on the Geo Map overlap; the list under the map carries the names.
4. The Cluster Map (chord diagram) shows less than the Matrix. Remove it, or say what it adds.

Follow the site layout rules in CLAUDE.md (a removed view leaves `VIEWS`, `switchView`, the nav and the script tags).

## Done when

- Each item is fixed or has a recorded reason
- `just site-smoke` and `just check` pass
