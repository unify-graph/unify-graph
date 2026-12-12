# Front end and analysis sweep: December 2026

A review of the site and of the analysis behind it, followed by fixes and a handful of new views. The review found that several pages made statements the data did not support, and that most structural measures either restated that the graph is a hub and its spokes or depended on which side of a pair a link was typed on.

[findings.md](findings.md) is the review as written, against `c7b9528`. This file records what changed and what is left.

## What changed

Ten pull requests on the GitHub mirror, merged in order. They were made there and not through `just land`; ticket 91 ported them to Forgejo `main` as one diff and ran the full `just check` on the result.

| PR | Change |
|---|---|
| 1 | Sole connector, cascade and structural-hole claims corrected; DugganUSA search runs on click, its result total escaped |
| 2 | Exposure Cascade view and data removed; pattern scores and interpretation labels removed from `networkx.json` and the Signatures tab |
| 3 | D3, topojson and the land outline served from `site/vendor/`; view and entity in the URL hash; `site-smoke` opens every view; capped mention counts shown as "1,000+" |
| 4 | `test_analyze.py` (analysis, TOON and FtM exports); `check_parity.py` (CUE against NetworkX); TOON header counts the data |
| 5 | All analysis on the undirected graph; power asymmetry and the composite bottleneck score removed; betweenness with the hub removed, with resampled rank ranges; `degree` node field |
| 6 | `index.html` split into `css/site.css` and `js/*.js`; narrow-screen layout and redraw on resize; BFS Reach, Evidence Map and Geo Map reworked; keyboard and screen-reader support; communities detected with the hub removed |
| 7 | Money Flows and Matrix views; `paid_to` on `#Flow` for flows recorded under a stand-in entity; landing text, about panel and comparison page rewritten |
| 8 | Hide hub and Link evidence toggles; uncited links list; source coverage table; documents per year on the timeline; Sole Connectors and BFS Reach folded into Structural; `methods.html` |
| 9 | One static `noindex` page per entity (`scripts/entity_pages.py`, `site/entity/`, build output) |
| 10 | Inspector and FtM export honour `paid_to` |

## Rules this established

These are in `AGENTS.md` under "Domain and source rules". In short:

- Links are undirected. No measure reads which entity's file a link is written in.
- No composite scores, and no inference of a network type, role or pattern from the graph's shape.
- A measure that ranks entities is computed with the hub removed and published with a rank range.
- Page text says what a measure is. It does not say what it implies about a person.
- A flow recorded under a stand-in entity names who was paid in `paid_to`.
- Entity pages are `noindex` and leave out notes, dates of birth and nationalities.
- The site loads nothing from another host; the one outside call runs on a button press.

## Still open

Not ticketed: ticket numbers are reserved on Forgejo with `just new-ticket`.

**Before the next publish**

1. Done in ticket 91: the sweep was ported to Forgejo `main` (the mirror's rewritten history shares no commits with it, so it was applied as a diff, not merged).
2. Done in ticket 91: the full `just check` passed on the result, including `analyze-test`, `check-parity` and `entity-pages-test`.
3. Check the publish steps against a site that is no longer one file and that has build output outside `site/data` (`site/entity/`).

**Data**

4. Six flows name a stand-in entity as `destination` (a settlement class, a fund, a regulator, a government). `paid_to` corrects the views and the FtM export; the flow-participant checks still count the stand-in. Real entities for those recipients would fix it at the source.
5. The vendored land outline (world-atlas, Natural Earth) is not in `.kb/sources.cue` or `docs/sources/README.md`.
6. The 1,000 cap on mention counts is inferred from the counts (21 entities at exactly 1000). Confirm it with the source.

**Site**

7. Done in ticket 103: force-graph nodes take keyboard focus, and Enter or Space selects one.
8. Done in ticket 103: the documents-per-year strip on the timeline shares the bars' year scale.
9. Done in ticket 103: co-located places on the Geo Map are drawn side by side, each joined by a line to its location.
10. Done in ticket 103: the Cluster Map (chord diagram) was removed; the Matrix and the Sole Connectors tab show what it showed.
11. Entity pages are `noindex` for now. Making them indexable is a decision about exposure of the people named, not a technical one.

**Docs**

12. `TODO.md`, `docs/plans/`, and the notebook may describe removed features or historical designs.
    Treat `docs/plans/2026-02-06-visualization-design.md` as historical, not current implementation.

## Audit scripts

[audit/](audit/) holds the scripts the review ran, as a record of method. They were written against `c7b9528`.

- `shoot.py` opens every view at two sizes, saves screenshots and logs errors and outside requests. Still runs; its list of views is the old one.
- `kbd.py` exercises keyboard access. Still runs.
- `checks.py`, `holes.py` and `null.py` recomputed the published measures, including the random-graph comparison for the pattern scores. They read fields and call functions that were removed, and no longer run on `main`.
