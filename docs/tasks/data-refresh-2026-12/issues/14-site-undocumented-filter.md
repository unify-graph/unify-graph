# 14 — Site undocumented filter

Type: task
Status: done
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

### 2026-12-09 (implementation)

Done on branch `ticket/14-site-undocumented-filter` (from `data/2026-12-batch4`). Current data: 132/135 documented. The 3 undocumented (Pam Bondi, Darren Indyke, Richard Kahn) cite nothing at all.

**Site (`site/index.html`)**
- One global switch, "Show undocumented", sits in the header. It defaults to on. Turning it off writes `#undocumented=hide` to the URL hash with `history.replaceState`; turning it on removes the key. The page reads the hash on load and on `hashchange`. Every view filters through one `shown(id)` helper, and switching re-renders the active view.
- Styling keys on `documented`, not `has_evidence`. The `.undoc-mark` class draws a dashed outline at reduced opacity on SVG marks: graph, scatter, radial, evidence map, geo map and timeline bars. Tables and badges get `.undoc-row` / `.undoc-badge`: the dashboard, sole connectors, cascade and structural tabs. The graph hides nodes with a class rather than inline `display`, so clearing the search can't unhide them. Links to hidden nodes are hidden too.
- Legend: an "undocumented (N[, hidden])" entry appears in all four graph legend states (clusters, communities, bottleneck, domain filter). Each non-graph view has a one-line note in its intro.
- The chord view draws clusters, not entities. With the switch off, hidden entities are left out of the arc sizes and chord counts. Arc tooltips show the undocumented share. SPOF marks still come from the full-graph analysis. Structural metrics are also computed on the full graph; the switch only hides rows there.
- The entity panel shows "No registered document yet" for undocumented entities, as do the graph, scatter and radial tooltips.
- The Gap Dashboard has an "Undocumented" card driven by `report.undocumented_entities` (count, no_evidence, details). It always lists every undocumented entity and says when they're hidden. A new "Undocumented" filter button sits next to the others.
- The header stat `evidence_coverage_pct` is replaced by "documented X/Y" (`total_entities - undocumented_entities`). The site no longer reads `evidence_coverage_pct`.
- The scatter's zone labels said DOCUMENTED/UNDOCUMENTED but were based on the evidence count. They now say CITED/NO CITATIONS, and the intro explains the difference.
- Fixed a pre-existing bug: `renderEvidenceMap` referenced the undeclared `documentsData` (the global is `docsData`), so the Evidence Map view threw a ReferenceError.

**Prose**
- `site/index.html` "Current state", `README.md:34` and `site/compare.html` had a stale "11.4%". Each now gives the documented share, explains cited vs documented, and says that most registered documents are DugganUSA-cited stubs that nobody has reviewed (282 of 309).
- In `index.html` the figures are `data-count` spans (`documented`, `entities`, `duggan_docs`, `documents`), filled from `site/data` at runtime.
- The README's Maxwell "zero evidence citations" claim was stale (she has 3 citations and is documented), so it's dropped.

**`scripts/check_counts.py`**
- New metrics: `documented`, `documents` and `duggan_docs` (source `"DOJ EFTA via DugganUSA"`).
- New check rules: "N/M entities are documented" and "N of the M registered documents". `--fix` rewrites them. Tested by setting wrong values, which were reported and fixed.
- The ticket-12/14 warning rule is retired. Any percentage on an evidence line now warns that `evidence_coverage_pct` is not published.
- The catch-all now also flags unclaimed "N documents" figures.

**Verification**
- `just check` passes (vet, kb-vet, build, check-counts): 0 mismatches. The 5 remaining warnings are NetworkX figures that predate this ticket.
- Ran Playwright with headless Chromium against `python3 -m http.server -d site 8080`. In every view with the switch on and off there were no JS errors. The only console error was a 401 from the live DugganUSA API call in the panel.
- The switch hides 3 graph nodes and their links, writes the hash, and survives a reload with `#undocumented=hide`. The legend and panel note render.
- Screenshots:
  - graph, switch on, panel on Pam Bondi (`graph-show-undocumented-on.png`, kept outside the repo)
  - graph, switch off (`graph-show-undocumented-off.png`, kept outside the repo)
  - Gap Dashboard card (`gap-dashboard-undocumented-card.png`, kept outside the repo)

Manual test steps:
1. `./build.sh && python3 -m http.server -d site 8080`.
2. Open the page and find the dashed, faded nodes. Click one to see "No registered document yet".
3. Uncheck "Show undocumented". The nodes disappear, the URL gets `#undocumented=hide` and the legend says "hidden".
4. Visit each tab and check the 3 entities are absent.
5. Reload. The switch stays off.
6. Check the box again. The hash key goes away.

Not covered:
- Undocumented entities have no location, temporal data or evidence, so the map, timeline and evidence-map styling was only checked in code, not seen on screen.
- `analysis` and `networkx` aggregates (sole-connector counts, BFS ring sizes, SPOF counts) are not recomputed without undocumented entities. The switch filters what is drawn, not the analysis.
