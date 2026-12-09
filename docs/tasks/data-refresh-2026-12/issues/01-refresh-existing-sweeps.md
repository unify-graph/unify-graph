# 01 — Refresh existing sweeps

Type: task
Status: ready-for-human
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
- **`epstein_archive_sweep.py`: source is dead.** `epsteininvestigation.org/api/download/entities`, `/api/entities` and `/api` all 308-redirect to `/` (HTML). Not fixable by command; where the data went is a question for 02.
- **`epstein_exposed_sweep.py`: works, 82/135 matched** (79 exact, 3 fuzzy). Writes the overlay to stdout, so redirect to a temp file, diff, then replace `epstein_exposed_ids.cue`. 1,846 persons in the API.
  - Most of the 53 unmatched are orgs/places (the API lists persons only).
  - Unmatched *people*, probably under other names: prince_andrew ("Andrew Mountbatten-Windsor"), virginia_giuffre, ken_starr, pam_bondi, eva_dubin, steve_cohen, philippe_laffont, alberto_gonzales, bart_stephens.
  - High-volume API persons not in the graph (input for 03): [withheld candidate] (39,857 docs), Paul Morris (30,205), Stewart Oldfield (28,153), Larry Visoski (27,747 docs, 158 flights), Bella Klein (26,158), Vahe Stepanian (17,415), Brice Gordon (14,917), Merwin de la Cruz (14,481), [withheld candidate] (14,232), Tazia Smith (12,065).
- **Entity count is 135**, not 132. Ticket texts and `.kb` descriptions still say 132.
- **OpenSanctions:** the old ES 8.14.3 setup no longer works with yente 5.x. Rebuilt as `deploy/yente/compose.yml` (ES 9.4.10, yente 5.5.0, civic manifest). Use `just yente-up` → `just yente-ready` → `just opensanctions`. The first index of the `default` collection takes ~15–30 min. A red/yellow cluster during indexing is normal on a single node.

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
