# 01 — Refresh existing sweeps

Type: task
Status: done
Blocked by: —

Re-run the scripts that only refresh overlays already in the repo. No policy decisions needed. `git diff --stat` afterwards measures how stale the graph is, which feeds 03.

Human because some scripts may need API keys, and `opensanctions_reconcile.py` needs the self-hosted yente pod (podman + ES) running.

## Commands

```bash
git switch -c data/2026-12-refresh
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python3 scripts/epstein_archive_sweep.py      # SRC-002
.venv/bin/python3 scripts/epstein_exposed_sweep.py      # SRC-003
.venv/bin/python3 scripts/wikidata_reconcile.py         # SRC-010 (114/132)
.venv/bin/python3 scripts/littlesis_enrich.py           # SRC-009 (81/88)
.venv/bin/python3 scripts/duggan_sweep.py               # SRC-007
# needs yente pod up:
.venv/bin/python3 scripts/opensanctions_reconcile.py    # SRC-008 (64/132)
./build.sh && git diff --stat
```

## Done when

- Each script run (or its failure noted below with the reason)
- `cue vet ./...` passes, `./build.sh` completes
- Diff summary recorded under `## Comments`

## Comments

### 2026-12-09 — first run

- **Run `./build.sh` first.** `wikidata_reconcile.py`, `duggan_sweep.py` and `opensanctions_reconcile.py` read `site/data/entities.json`; without it they crash with `FileNotFoundError`.
- **`epstein_archive_sweep.py`: source is dead.** `epsteininvestigation.org/api/download/entities`, `/api/entities` and `/api` all 308-redirect to `/` (HTML). Not fixable by command; where the data went is a question for 02. **Resolved (02):** the site was retired in late May 2026 and the data didn't move. The script now reads the Wayback capture from 2026-02-15. That run gave 1 new match (`pam_bondi`), and the overlay has been regenerated.
- **`epstein_exposed_sweep.py`: works, 82/135 matched** (79 exact, 3 fuzzy). Writes the overlay to stdout, so redirect to a temp file, diff, then replace `epstein_exposed_ids.cue`. 1,846 persons in the API.
  - Most of the 53 unmatched are orgs/places (the API lists persons only).
  - Unmatched *people*, probably under other names: prince_andrew ("Andrew Mountbatten-Windsor"), virginia_giuffre, ken_starr, pam_bondi, eva_dubin, steve_cohen, philippe_laffont, alberto_gonzales, bart_stephens.
  - High-volume API persons not in the graph (input for 03): [withheld candidate] (39,857 docs), Paul Morris (30,205), Stewart Oldfield (28,153), Larry Visoski (27,747 docs, 158 flights), Bella Klein (26,158), [withheld candidate] (17,415), [withheld candidate] (14,917), [withheld candidate] (14,481), [withheld candidate] (14,232), [withheld candidate] (12,065).
- **Entity count is 135**, not 132. Ticket texts and `.kb` descriptions still say 132.
- **OpenSanctions:** the old ES 8.14.3 setup no longer works with yente 5.x. Rebuilt as `deploy/yente/compose.yml` (ES 9.4.10, yente 5.5.0, civic manifest). Use `just yente-up` → `just yente-ready` → `just opensanctions`. The first index of the `default` collection takes ~15–30 min. A red/yellow cluster during indexing is normal on a single node.

### 2026-12-09 — reconcile scripts clobbered manual review (branch `worktree-opensanctions-review-guard`)

- **`wikidata_reconcile.py` and `opensanctions_reconcile.py` rewrote their overlays from scratch**, deleting the review that existed only as `REMOVED` comments. The Wikidata rerun was swept into `6274f93` ("kb: bump manifest cue_version"): steve_cohen became the congressman, and gordon_brown, george_mitchell, stephanopoulos, martin_nowak and paul_cassell became namesakes. The OpenSanctions rerun (not committed) put adam_back and martin_nowak on the Polish wanted list, brad_edwards and sarah_kellen on HHS exclusion lists, trump → Donald Trump Jr. and sergey_brin → a Wagner PMC member.
- **Cause:** top-1 name match. yente ties namesakes at 1.00, and the scripts ignored known QIDs and read the stale `site/data/entities.json`.
- **Fix:** `reconcile_review.cue` holds the decisions (confirmed / rejected / none / notes). Both scripts read entities and decisions from CUE, keep accepted IDs, auto-add only exact-QID yente records with agreeing names and birth years, and queue everything else in `scripts/*_results.json`. A write that would drop or change an accepted ID with no review entry is refused. See the README section "Review decisions for Wikidata and OpenSanctions IDs".
- **False positives the earlier review had kept**, now rejected: marie_villafana → Mari Carmen Maeztu (Spanish politician); richard_branson → Brandon Prichard (North Dakota legislator); boris_nikolic → yente merges the right item with a Montenegrin official.
- **Review queue (not in the overlays):** OpenSanctions has adam_back, adriana_ross, alfredo_rodriguez, brad_edwards and steve_cohen, all namesakes so far. Wikidata has darren_indyke Q138011519 ("American lawyer, born 1965", plausible) and richard_kahn (all hits are namesakes).
- **9 accepted OpenSanctions IDs are missing from the civic index** (barclays, epstein, financial_trust, highbridge_capital, l_brands, liquid_funding, morgan_stanley, naomi_campbell, sergey_brin). They're kept, and probably came from a run against a larger dataset.

### 2026-12-09 — alias check + rhowardstone dry-run

`scripts/rhowardstone_merge.py` is also an existing sweep (missing from the command list above). Run it with `--dry-run` first; without the flag it emits the CUE overlay to stdout.

**Unmatched people that the sources DO have, under another name** (Epstein Exposed `/api/v1/persons`, searched by surname):

| Entity | Exposed slug | rhowardstone |
|---|---|---|
| ken_starr | `kenneth-starr` | — |
| pam_bondi | `pamela-j-bondi` | — |
| eva_dubin | `eva-andersson-dubin` | — |
| prince_andrew | not found under Andrew/York/Mountbatten | registry has "Prince Andrew" (score 19), unmatched because our name is "Andrew Mountbatten-Windsor" |
| virginia_giuffre | not found under Giuffre/Roberts | — |
| steve_cohen | ambiguous (many Cohens, no Steve/Steven) | — |
| philippe_laffont, alberto_gonzales, bart_stephens | no hits | — |

rhowardstone also misses gordon_brown and james_comey, which Exposed matches.

**Root cause:** `#Entity` has no `aliases` field, so the sweeps match on one display name only. Proposed fix goes to 03.

**rhowardstone registry: 1,614 entries** (1,610 non-redacted). *Correction (2026-12-09, 02 research):* the registry was already this size in February. The 524 in `.kb/sources.cue` counts the curated knowledge graph, which grew to 606 in v6 (2026-11-22). The licence is now CC BY-NC-SA 4.0. 82/135 matched → **~1,528 unmatched registry entries** = the candidate pool for 03. Its top "not tracked" list includes surname-only duplicates of entities we already have ("Trump", "Clinton", "Wexner", "Prince Andrew"), so the pool needs dedup before it is usable. Real new candidates near the top: [withheld candidate] (score 116, 2 sources), Larry Visoski (95, 3 sources), [withheld candidate], Frederic Fekkai, [withheld candidate]. "Ross" (286) is ambiguous (adriana_ross?).

## Answer

Closed 2026-12-09. The remaining refreshes moved into the tickets that rewrite those sweeps, so re-running the old scripts now would be wasted work.

| Sweep | State | Where it continues |
|---|---|---|
| `epstein_archive_sweep.py` (SRC-002) | Done: reads the 2026-02-15 Wayback capture (`522f316`); source defunct | — |
| `wikidata_reconcile.py` (SRC-010) | Done with namesake guards + `reconcile_review.cue` (`68466c2`, `5eefaf2`) | 11 (aliases → re-run in review mode) |
| `opensanctions_reconcile.py` (SRC-008) | Done, same guards | 11 |
| `littlesis_enrich.py` (SRC-009) | Refreshed 2026-12-09 (`6274f93`) | 11 |
| `epstein_exposed_sweep.py` (SRC-003) | Last overlay 2026-04-25; v1 run gave 82/135, overlay not replaced | 16 (v2 export, after 11) |
| `duggan_sweep.py` (SRC-007) | Last run 2026-02-07 | 13 (also registers `#Document` stubs) |
| `rhowardstone_merge.py` (SRC-004) | Dry-run only; not refreshed, since v6 is leads-only (ADR-009); v3-era IDs stay | 17 (as leads) |
