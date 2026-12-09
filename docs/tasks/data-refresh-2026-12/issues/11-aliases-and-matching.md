# 11 — Aliases and matching

Type: task
Status: ready-for-agent
Blocked by: 10

Spec: [spec.md](../spec.md)

## What

ADR-004: every sweep matches on `name` + `aliases`.

- Add aliases for entities that miss under naming alone. Known: `prince_andrew` ("Prince Andrew", "Andrew Mountbatten-Windsor", "Duke of York"), `ken_starr` ("Kenneth Starr"), `pam_bondi` ("Pamela J. Bondi", "Pamela Bondi"), `eva_dubin` ("Eva Andersson-Dubin"). Also check `virginia_giuffre` ("Virginia Roberts") and `steve_cohen` ("Steven A. Cohen"). See ticket 01 Comments.
- Extract one shared helper (e.g. `scripts/_match.py`): normalise names (case, diacritics, punctuation, honorifics) and match against name + aliases. Use it in `epstein_exposed_sweep.py`, `rhowardstone_merge.py`, `wikidata_reconcile.py`, `littlesis_enrich.py`, `opensanctions_reconcile.py` and `duggan_sweep.py`.
- **Respect `reconcile_review.cue`** (on `main` since `68466c2`). The shared matcher must never override a `confirmed`/`rejected`/`none` decision there, and must keep the namesake guards (no top-1 auto-accept on ties). Aliases widen recall, so run the Wikidata/OpenSanctions sweeps in review mode after adding them, and check the queue for new namesakes.
- Re-run the Exposed and rhowardstone sweeps (dry-run first) and record the match-count change in Comments.

## Done when

- The four known misses now match in Epstein Exposed and/or rhowardstone
- No sweep has its own name matcher left
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
