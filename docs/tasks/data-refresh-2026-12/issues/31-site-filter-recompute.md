# 31 — Site filter recompute

Type: task
Status: done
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

### 2026-12-09 (implementation)

Done on branch `ticket/31-site-switch-caveat`, in three commits. Only `site/index.html` changes.

**Changes**
- Header:
  - The switch reads "Show undocumented (N)". N counts the graph nodes with `documented: false`, the same number the in-view notes use.
  - The caveat "Counts and analysis use the full graph; the switch only hides entities." sits under the switch.
  - At N = 0 the checkbox is disabled. It still reflects the hash, so `#undocumented=hide` loads cleanly (unchecked, disabled, nothing hidden).
  - The "documented X/Y" header stat is unchanged and full-graph.
- The same caveat is in the Sole Connectors, Exposure Cascade, Structural and Cluster Map intros.
- The figures those views display are now full-graph; their row lists stay filtered:
  - the Structural cards: holes, cascade risk, low affinity, fragility;
  - the Exposure Cascade Wave 1 and Wave 2 totals.
- Entity panel: it refreshes on every toggle, from any view.
  - When a toggle hides the selected entity, the selection and highlights are cleared and the panel goes back to "Click a node to inspect".
  - A visible selection is re-rendered. Its connection lists drop hidden entities. The "N out / M in" counts stay full-graph and get an "(k undocumented hidden)" note.

**Two selection paths, on purpose.** Toggling closes the panel for a hidden selection. Clicking a hidden entity on the Gap Dashboard's Undocumented card still opens it, with the "(hidden by "Show undocumented")" note. That card always lists every undocumented entity.

**Needs human confirmation: Cluster Map reverses ticket 14.**
- The chord arcs and chords now count every entity, whatever the switch says, so the caveat holds there too. Ticket 14 left hidden entities out of the arcs.
- This is its own commit ("site: Cluster Map counts hidden entities too"). Reverting it alone restores ticket 14's chord behaviour, and the intro then names that view as an exception to the caveat.

**Code review** (Standards and Spec reviewers):
- Fixed:
  - the caveat text was duplicated in the header and in a constant;
  - the switch label and the notes used two count sources;
  - two places wrote the checkbox state;
  - `nodes` in `renderStructural` is renamed `shownNodes`;
  - the comment cited the ticket instead of ADR-007;
  - the panel's connection names and ids were unescaped (pre-existing).
- Left as is:
  - the "(N)" label shows at every count, not only at 0;
  - at 0 with the hide hash, the switch is unchecked and disabled;
  - the cascade's hidden-count note sits on "Total exposed" only;
  - a feared double count in "(k undocumented hidden)" is not a bug, because the inbound list already excludes outbound neighbours.

**Tests**
- `just check` passes (vet, kb-vet, build, check-counts, docs-test). `check_counts.py --fix`: 0 mismatches. The 5 NetworkX warnings predate this ticket.
- The Playwright check passes 90/90 checks, with no JS errors or console errors:
  - Real data: the 11 views with the switch on, then loaded with `#undocumented=hide`. The switch is disabled at "(0)", the caveat shows in the header and in the 4 views, and the hide hash loads cleanly.
  - Fixture: Bill Gates is marked undocumented in intercepted `graph.json`/`report.json` responses; tracked data is untouched. All 11 views have no errors in either switch state.
  - Fixture, switch behaviour:
    - The switch enables and reads "(1)".
    - Hiding the selected entity empties the panel and hides its node.
    - Toggling from Sole Connectors and returning to Graph leaves no stale panel.
    - A selected documented entity's lists drop the hidden neighbour, with a count of 1.
    - The Structural, Cascade, Sole Connectors and chord figures are identical in both states.
    - A card click on a hidden entity shows the note.
    - Loading with `#undocumented=hide` unchecks the switch.
- The script is not in the repo, because the repo has no browser-test location. It lives in the agent worktree as `.e2e/test_switch.py`, untracked. To run it after `./build.sh`:
  `LD_LIBRARY_PATH=/tmp/t14libs/root/usr/lib/x86_64-linux-gnu /tmp/t14pw/bin/python -I .e2e/test_switch.py`
  - It serves `site/` on a free port and stubs the DugganUSA API.
  - Node `playwright` isn't installed here, so it uses the Python Playwright venv and the NSS libraries extracted for ticket 14. It records no trace, so `--trace off` doesn't apply.
  - Screenshots, kept outside the repo, confirmed the header layout at 1400 and 1100 px.

**2026-12-09 (human):** keep the full-graph Cluster Map (commit d5cb609); this supersedes ticket 14's chord behaviour.
