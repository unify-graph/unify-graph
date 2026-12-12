# 103 — Site polish left by the sweep: graph keyboard focus, timeline strip, Geo Map overlap, Cluster Map

Type: task
Status: done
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

## Comments

**2026-12-12:** Item 1, graph keyboard focus. `a11y.js` did not cover the nodes: its decorator only finds elements with an `onclick` attribute, and D3 click handlers set none. Each node now has `tabindex`, `role="button"` and a label with its name and connection count, and Enter or Space selects it. Nodes faded by a domain filter leave the Tab order. The focused node gets a white ring with a blue glow. The graph's SVG is now a labelled group rather than an image, because screen readers hide the contents of an image. The site smoke test focuses a node, presses Enter and checks that the node is selected.

**2026-12-12:** Item 2, timeline documents strip. On the timeline, the strip now uses the bars' year scale, width and left margin. It sits in the same scrolling box as the bars, so the two scroll together. The scale starts in 1955 so it covers the earliest dated document (1959). In the browser, the strip's 2000 bar lands within 1 px of the 2000 tick on the axis. The Corpus view draws the strip as before.

**2026-12-12:** Item 3, Geo Map overlap. The projection is fitted to the places. Places whose markers would touch are drawn as a group: the markers sit on a small ring around the group's centre, each joined by a line to a dot at its real location, and the number sits outside its marker. Places are grouped in list order, and groups are merged until no rings touch, so the layout is the same every time. No library was added. In the browser, none of the 8 markers overlap (the three New York places and the two Palm Beach places were stacked before). The old zoom handler set every group's transform and collapsed the markers; one root group now carries the zoom.

**2026-12-12:** Item 4, Cluster Map removed. It drew cross-cluster link counts and sole-connector pairs. The Matrix grouped by cluster shows the same links entity by entity, and the Structural view's Sole Connectors tab lists the sole pairs. The chord also counted each declaration rather than each pair, which double-counted links that both entities list: 455 cross-cluster declarations for 272 linked pairs. Its tooltip also called a sole connector a "single point of failure", which the methods page says it is not. Removed: the nav button, the `VIEWS` entry, the `switchView` branch, the script tag and `view-chord.js`; the README list of views is updated. The view had no CSS of its own, and the smoke test opens the views it finds in the nav, so neither needed a change. Old `#view=chord` links open the graph.
