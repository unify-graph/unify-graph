# Front end and analysis sweep: findings

Date: 2026-12-10. Tree: GitHub mirror `main` at `c7b9528`. Built with CUE v0.18.0, networkx 3.7.
Graph at this commit: 164 entities, 366 connected pairs (621 declared links), 19 clusters.

Method: built the site with `build.sh`, opened all 11 views in headless Chromium at 1440x900 and 390x844, logged console errors and outside requests, then recomputed the published metrics from `site/data` with NetworkX and compared them to what the pages say. Scripts used are listed at the end.

Baseline: build passes, `check_counts.py` reports 0 mismatches, `site_smoke.py` reports 0 errors, no console errors in any view at either size.

**This report describes the tree at `c7b9528`, before any fix.** Every finding below has since been addressed; the table says where. The README in this directory lists what changed and what is still open.

| Finding | Addressed in |
|---|---|
| A1 sole connector claim | PR 1 (wording), PR 5 (undirected definition) |
| A2 exposure cascade | PR 1 (wording), PR 2 (view and data removed) |
| A3 structural holes degree | PR 1, PR 5 (`degree` field) |
| A4 pattern scores | PR 2 (removed) |
| B1 hub and spokes | PR 5 (hub-removed betweenness, rank ranges), PR 8 (Hide hub) |
| B2 direction as signal | PR 5 |
| B3 bottleneck score | PR 5 (removed) |
| B4 communities | PR 6 (detected with the hub removed) |
| B5 mention cap | PR 3 (shown as "1,000+") |
| B6 parity and tests | PR 4 |
| C1 third-party lookups | PR 1 (search on click) |
| C2 unescaped value | PR 1 |
| C3 outside hosts | PR 3 (vendored) |
| C4 phone layout | PR 6 |
| C5 keyboard | PR 6 |
| C6 deep links | PR 3 |
| C7 unreadable views | PR 6 |
| C8 structure | PR 6 (split), PR 3 (smoke test opens every view) |

## A. Claims the data does not support (fix first)

These are statements on a public page about named, mostly living people.

### A1. Sole Connectors: "Removing them disconnects those communities" is false for all 51 pairs

Removing the listed entity leaves the two clusters connected in 51 of 51 cases. The metric is "only entity in cluster X that declares a link to cluster Y". It is computed on declared direction, so it also depends on which side of a pair the link was typed on. Ignoring direction, 3 of the 51 are not even the only direct link.

The same pairs feed the "SPOF" count on the Structural view, the orange chords on the Cluster Map, and the bottleneck score (weight 3).

### A2. Exposure Cascade: "Wave 1 = directly named in testimony" is not what is computed

Wave 1 is the set of graph neighbours. Wave 2 is their neighbours. No testimony data is involved. Because 155 of 163 other entities are one hop from the centre, the two published cascades "expose" 158 and 156 of 163 entities: nearly the whole graph, whoever is chosen. Each list includes entities typed Victim, Witness, Informant and Prosecutor under the heading "who's at risk".

The view carries no information beyond "this is one connected graph" and its framing is the riskiest thing on the site. Recommendation: remove the view, or reduce it to a neutral two-hop neighbourhood lookup with no "cooperates" or "at risk" wording.

### A3. Structural Holes: 17 of the 21 listed entities have exactly one neighbour

The page counts degree as `connection_count + inbound_count`, which counts a reciprocated link twice. A node with one neighbour passes the "degree 2+" filter, has zero neighbour pairs, gets a clustering coefficient of 0, and is labelled "the information broker". With true degree the count is 4, and 3 of those have degree 2 (one neighbour pair, so 0% or 100% are the only possible values). The Degree column is wrong for 142 of 164 rows.

### A4. Signatures: the crime-pattern scores do not separate this graph from a random one

`pattern_match` publishes ten scores (trafficking 0.52, sexual exploitation 0.62, organized crime 0.83, regulatory capture 0.94, and so on). I ran the same function on 20 random graphs with the same degree sequence:

| Pattern | Real | Random, same degrees |
|---|---|---|
| trafficking | 0.52 | 0.52 |
| intelligence_covert | 0.58 | 0.58 |
| coercive_control | 0.64 | 0.64 |
| sexual_exploitation | 0.62 | 0.60 |
| ponzi_fraud | 0.52 | 0.50 |
| money_laundering | 0.75 | 0.62 |
| corruption_patronage | 0.73 | 0.61 |
| organized_crime | 0.83 | 0.63 |
| regulatory_capture | 0.94 | 0.66 |
| social_network | 0.32 | 0.28 |

Five scores are the same as random. Every crime pattern scores at least 0.48 on a hub with uniformly random edges. The four that exceed the random baseline do so because of community and core structure, which here comes from how the clusters were curated.

The per-metric interpretations have the same problem:

- "small-world, consistent with covert/dark networks": average path length is 2.06 because everything is one or two hops from the hub. Any graph collected outward from one person has this.
- "low triadic closure (strategic compartmentalization)": global transitivity of 0.057 is what a 155-spoke hub produces arithmetically.
- "high reciprocity (trust-based co-offending pattern)": reciprocity is 0.82 because 111 of 366 pairs were entered on one side only. `validate.cue` already reports those as a data gap.
- "strong core-periphery (corruption / elite capture pattern)": the 13-node core is the set of entities with the most curated cross-links.

Recommendation: take `pattern_match` and the interpretation strings off the public site. Keep the raw metrics if wanted, each with a random-graph baseline next to it.

## B. Analysis validity

### B1. The graph is a hub and its spokes, and most metrics restate that

- The central entity has degree 155 of 163 and touches 42% of all pairs. Betweenness: 0.93 for the hub, 0.033 for second place, about 0.012 for third to sixth.
- Hop distribution: 155 at hop 1, 8 at hop 2. The BFS Reach view is one ring.
- Without the hub the graph falls into 34 components (largest 126, 29 isolates).

Rankings below the hub are fragile. Dropping a random 10% of pairs 200 times, the betweenness top 10 (hub excluded) keeps 6 of 10 on average and as few as 3. PageRank keeps 9 of 10, but PageRank on the undirected graph correlates 0.98 with plain degree, so it adds nothing to a degree count.

Recommendation: report hub-removed metrics as the primary view, show degree instead of PageRank, and publish rank intervals from resampling instead of single ranks.

### B2. Declared direction is treated as a gap in one place and as signal in six

`validate.cue` reports one-way links as missing reciprocals. The following use the same direction as if it meant something: PageRank (directed), in/out degree centrality, power asymmetry ("pure authority" / "pure claimer"), cascading orphans ("lose ALL inbound"), bottleneck score (inbound + 3 x sole pairs + 2 x cascade), sole connectors, reciprocity. Directed and undirected PageRank correlate 0.78, so the entry direction moves ranks materially.

Recommendation: decide once. Either direction is semantic (then stop flagging one-way links as gaps and document what A to B means) or it is not (then compute everything on the undirected graph). I recommend the second.

### B3. Bottleneck score

Weights 1, 3 and 2 are inherited from the infrastructure model. Two of the three inputs are the artefacts in A1 and B2. The score correlates 0.78 with plain degree. The Bottleneck colour mode on the main graph and the ranking tab both rest on it.

### B4. Communities

Greedy modularity gives 14 communities (Q = 0.39). The manual clusters score Q = 0.13 on the same graph. Louvain gives 9 to 11 depending on seed. With the hub removed, Q rises to 0.65 across 44 communities, which says the hub is what blurs the partition. The "disagreement" counter (98 of 164) therefore mostly measures the hub effect. Run detection on the hub-removed graph before comparing with manual clusters.

### B5. Mention counts look capped

21 entities have `mention_count` of exactly 1000; only 2 exceed it. That pattern suggests a result cap in one source. The Evidence Gaps scatter draws a vertical line of dots at 1k on a log axis, and the Gap Dashboard sorts on the value. I did not find the cap in `duggan_sweep.py`, so treat this as unconfirmed. If confirmed, show "1000+" and exclude capped values from ordering.

### B6. Parity and tests

- Hop distance: CUE and NetworkX agree for all 164 entities.
- Clustering coefficient: the CUE definition matches NetworkX; the error in A3 is in the page, not the model.
- `analyze.py`, `toon_export.py` and `ftm_export.py` have no test files.
- `check_counts.py` pins community figures, but nothing checks CUE against NetworkX where both compute the same thing.

## C. Front end

### C1. Visitor lookups went to a third party on every click

Selecting any entity called `analytics.dugganusa.com` with the entity's name, automatically. That host saw which names each visitor inspected, with IP and referrer. Fixed in the patch: the search now runs on a button press, with a line saying where the name is sent.

Related: the About panel says DugganUSA text is never used, while the inspector displays titles and snippets returned live by that API. The text is not republished, but the wording and ADR-010 should cover this case explicitly.

### C2. One unescaped value from the third-party response

Titles and snippets from the DugganUSA response are escaped. `total` was not: a string value there went into `innerHTML` as is. Fixed in the patch. The remaining unescaped insertions are values from the CUE model's own enums (cluster names, confidence levels), which is acceptable.

### C3. Runtime dependencies on three outside hosts

`d3js.org` (D3, topojson) and `cdn.jsdelivr.net` (world-atlas) are loaded at runtime with no integrity hashes. If d3js.org is unreachable the whole site is blank. Vendor all three into `site/vendor/` and add them to `check_site_data.py` and the Dataset markup rules.

### C4. No phone layout

At 390 px wide the page lays out about 1047 px wide. The header title overlaps the counters, the tab bar is cut off after four tabs, and the inspector is off screen. There are no `@media` rules and no resize handlers, so charts do not redraw when the window changes.

### C5. Keyboard and screen readers

185 click targets are not buttons or links (table rows with `onclick`, SVG nodes). 39 elements are focusable in total. There are no key handlers and one ARIA attribute. None of the 11 views can be operated without a pointer.

### C6. No deep links

The URL hash stores only the "show undocumented" switch. The current view and selected entity are not in the URL, so a view or an entity cannot be linked or cited. For a dataset with a CITATION.cff this matters.

### C7. Views that do not read

- Evidence Map: 536 document labels on the left and 164 entity labels on the right overprint into solid blocks. Needs filtering or aggregation by source before it is usable.
- BFS Reach: one ring of 155 overlapping labels (see B1).
- Geo Map: about four visible points on a mostly empty basemap, with co-located labels overprinting.
- Evidence Gaps: labels collide along the 1k line (see B5).
- Header: the "show undocumented" help text wraps into four cramped lines at 1440 px.

### C8. Structure

`index.html` is 2,735 lines with all CSS and JS inline. `site-smoke` covers the inspector only. Recommendation: after the fixes above, split into ES modules (one per view, no build step) and extend `site-smoke` to open every view and assert that each renders at least one mark.
