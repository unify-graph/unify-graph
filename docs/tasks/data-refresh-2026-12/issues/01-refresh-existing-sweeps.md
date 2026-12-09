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
