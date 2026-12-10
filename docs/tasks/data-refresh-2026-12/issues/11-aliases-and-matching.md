# 11 — Aliases and matching

Type: task
Status: done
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

## Comments

### 2026-12-09 — implemented (branch `ticket/11-aliases-and-matching`)

**Aliases added** (`people.cue`, public names only):

| Entity | aliases | Seen in source as |
|---|---|---|
| prince_andrew | "Prince Andrew", "Duke of York" | Exposed "Prince Andrew"; rhowardstone `prince-andrew` (its own alias: "Duke of York") |
| ken_starr | "Kenneth Starr", "Kenneth W. Starr" | Exposed `kenneth-starr` |
| pam_bondi | "Pamela Bondi", "Pamela J. Bondi", "Pamela Jo Bondi" | Exposed + rhowardstone `pamela-j-bondi` |
| eva_dubin | "Eva Andersson-Dubin" | Exposed + rhowardstone `eva-andersson-dubin` |
| virginia_giuffre | "Virginia Roberts Giuffre", "Virginia Roberts" | rhowardstone lists both as aliases of `virginia-giuffre` |
| steve_cohen | "Steven A. Cohen" | none yet |

**Doubtful, not added:** "Eva Andersson" (maiden name, but a common Swedish name, so namesake risk). "Steven Cohen" (a common name, and close to the congressman Steve Cohen; the middle initial is what tells them apart). "Andrew Windsor" and "Andrew Albert Christian Edward" (rhowardstone uses the second; not needed for any match so far).

**Shared matcher `scripts/_match.py`.** Entities and aliases are loaded live from CUE (`cue export -e entities .`), not from `site/data`.
- Normalising: NFKD to ASCII, lowercase, punctuation to spaces, apostrophes dropped. Leading Mr/Mrs/Ms/Dr/Prof/Sir/Dame/Hon/Rev is dropped only when two or more tokens remain.
- Jr/Sr/II/III and titles such as Prince or Duke are kept. "Donald Trump Jr." never equals `trump`, and "Prince Andrew" never collapses to "andrew".
- Exact matching is tiered: the entity's display name beats its aliases, and the source's primary name beats the source's own aliases. This is needed because rhowardstone files the same person twice: `ken-starr` and `kenneth-starr` (alias "Ken Starr"), likewise `eva-dubin`/`eva-andersson-dubin`, `tom-pritzker`/`tomas-pritzker`, `les-wexner`/`leslie-wexner`, and `duke-of-york`/`prince-andrew`.
- Two distinct records in the best tier count as ambiguous and are never matched.
- Fuzzy matching (ratio 0.85, unchanged) runs only on names of two or more tokens and never across a Jr/Sr difference. Two candidates within 0.02 of each other count as ambiguous.
- One-token names ("Barclays") still match exactly.
- `reconcile_common.names_agree` (the exact-QID auto-accept gate) moved into `_match.py` unchanged. It is still given the display name only, never aliases.
- Self-test: `python3 scripts/_match.py --selftest`, also run by `just reconcile-test`. It covers the four known misses, Jr vs trump, bare "Andrew"/"Trump", source duplicates, and fuzzy ties.

**Scripts switched:** epstein_exposed_sweep, rhowardstone_merge, wikidata_reconcile (searches name + each alias; hits go to the queue only), opensanctions_reconcile (yente gets name + aliases; tie and birth-year flags unchanged), littlesis_enrich (searches name + aliases; ties are reported as ambiguous instead of taking top-1), duggan_sweep (only the entity load and the query: queries name + aliases and keeps the response with the most hits; output code untouched for ticket 13), epstein_archive_sweep and propublica_enrich (neither was on the list, but both had their own matcher). Each one now loads entities from CUE. `grep -l 'difflib\|SequenceMatcher\|get_close_matches' scripts/*.py` now returns only `_match.py`. ProPublica was re-run from a temp dir and its `propublica_enriched.json` is byte-identical: the only search-picked match, Terramar Project → "Terramar Project Inc", is kept.

**Sweep re-runs (dry-run / --out-dir only, nothing written to the repo):**

| Sweep | Before (same day, old code) | After | Change |
|---|---|---|---|
| Epstein Exposed | 82/135 (79 exact, 3 fuzzy) | 86/135 (79 exact, 4 alias, 3 fuzzy) | +eva_dubin, +ken_starr, +pam_bondi, +prince_andrew; no losses, no ambiguous |
| rhowardstone (registry, leads-only per ADR-009) | 82/135 | 84/135 | +pam_bondi, +prince_andrew; no losses. `rhowardstone_ids.cue` not touched |
| Epstein Archive (Wayback 2026-02-15) | 54 in overlay | 55 | +prince_andrew ("Prince Andrew"); overlay not regenerated |
| Wikidata (`--out-dir`) | 115 QIDs, queue darren_indyke + richard_kahn | identical | All aliased entities already hold QIDs, so aliases did not change the search |
| OpenSanctions (yente was up, `--out-dir`) | 59 accepted | 59 accepted (+0 −0), overlay identical | Queue unchanged: adam_back, adriana_ross, alfredo_rodriguez, brad_edwards, steve_cohen ("Steve Chen", tie). No new namesakes |
| LittleSis (run from a temp dir, so the repo files were untouched) | 86 IDs in `littlesis_ids.cue` | 88 | +eva_dubin, +marie_villafana; no drops after the keep-existing fix below; overlay not replaced |
| DugganUSA | not run | — | Writes results JSON; the run belongs to 13 |

**LittleSis.** The first run with the shared matcher refused 9 accepted IDs as ties. LittleSis lists namesakes under identical names: two "Donald Trump", two "Peter Thiel", three "Steve Cohen", and likewise alfredo_rodriguez, brad_edwards, gordon_brown, josh_harris and robert_mueller. Geoffrey Berman ties between "Geoffrey S" and "Geoffrey L". The old code took search-rank top-1. To stop a rerun dropping reviewed IDs, `littlesis_enrich.py` now keeps any ID already in `littlesis_ids.cue`, the same policy the reconcile scripts use. The tie guard applies only to entities with no ID. New matches: eva_dubin → "Eva Andersson-Dubin" (37772, via the alias) and marie_villafana → "A. Marie Villafaña" (337781, fuzzy 0.94 after diacritics; plausibly the AUSA, **check before trusting**). **[open]** The kept top-1 IDs for these 9 were never reviewed against their namesakes, and LittleSis has no review file like `reconcile_review.cue`.

Still unmatched in Exposed: alberto_gonzales, bart_stephens, philippe_laffont, steve_cohen and virginia_giuffre (Exposed has no Giuffre or Roberts entry). rhowardstone has no gordon_brown or james_comey entries at all; its "[withheld candidate]" is a different person. Next step for the Exposed overlay: ticket 16.
