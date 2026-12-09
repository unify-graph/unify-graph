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
- **`epstein_archive_sweep.py`: source is dead.** `epsteininvestigation.org/api/download/entities`, `/api/entities` and `/api` all 308-redirect to `/` (HTML). Not fixable by command; where the data went is a question for 02. **Resolved (02):** the site was retired in late May 2026 and the data didn't move. The script now reads the Wayback capture from 2026-02-15. That run gave 1 new match (`pam_bondi`), and the overlay has been regenerated.
- **`epstein_exposed_sweep.py`: works, 82/135 matched** (79 exact, 3 fuzzy). Writes the overlay to stdout, so redirect to a temp file, diff, then replace `epstein_exposed_ids.cue`. 1,846 persons in the API.
  - Most of the 53 unmatched are orgs/places (the API lists persons only).
  - Unmatched *people*, probably under other names: prince_andrew ("Andrew Mountbatten-Windsor"), virginia_giuffre, ken_starr, pam_bondi, eva_dubin, steve_cohen, philippe_laffont, alberto_gonzales, bart_stephens.
  - High-volume API persons not in the graph (input for 03): [withheld candidate] (39,857 docs), Paul Morris (30,205), Stewart Oldfield (28,153), Larry Visoski (27,747 docs, 158 flights), Bella Klein (26,158), Vahe Stepanian (17,415), Brice Gordon (14,917), Merwin de la Cruz (14,481), [withheld candidate] (14,232), Tazia Smith (12,065).
- **Entity count is 135**, not 132. Ticket texts and `.kb` descriptions still say 132.
- **OpenSanctions:** the old ES 8.14.3 setup no longer works with yente 5.x. Rebuilt as `deploy/yente/compose.yml` (ES 9.4.10, yente 5.5.0, civic manifest). Use `just yente-up` → `just yente-ready` → `just opensanctions`. The first index of the `default` collection takes ~15–30 min. A red/yellow cluster during indexing is normal on a single node.
