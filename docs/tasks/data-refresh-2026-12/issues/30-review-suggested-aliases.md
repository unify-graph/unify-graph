# 30 — Review suggested aliases

Type: task
Status: ready-for-human
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Ticket 19's fuzzy matching surfaced likely aliases that were not written: "Kathy Ruemmler" (kathryn_ruemmler), "JPMorgan Chase" (jp_morgan), "Leslie Wexner" (les_wexner?), "William P. Barr" (bill_barr). Ticket 11 held back "Eva Andersson" and "Steven Cohen" because of namesake risk. Decide each one, add the accepted aliases to `people.cue`/`organizations.cue`, then re-run the sweeps in review mode.

## Done when

- `just check` passes

## Comments

**2026-12-09 decisions (human review).** Accepted, as written to the entity records:

| Entity | Aliases added | Why |
|---|---|---|
| `kathryn_ruemmler` (people.cue) | "Kathy Ruemmler" | Rare surname; 9 fuzzy hits in ticket 19 |
| `wexner` (people.cue) | "Leslie Wexner", "Leslie H. Wexner" | Exact matching is per n-gram, so the middle-initial form needs its own alias |
| `bill_barr` (people.cue) | "William P. Barr" | Majority report form |
| `alberto_gonzales` (people.cue) | "Alberto R. Gonzales" | Majority report form (from ticket 19's list, not in the original ticket) |
| `robert_mueller` (people.cue) | "Robert S. Mueller", "Robert S. Mueller III" | `_match.py` drops an n-gram followed by Jr/Sr/II/III, so the "III" form needs its own alias |
| `jp_morgan` (financial_institutions.cue) | "JPMorgan Chase", "J.P. Morgan Chase" | A bare "J.P. Morgan" is deliberately not an alias (historical person / brand) |
| `little_st_james` (properties.cue) | "Little Saint James", "Little Saint James Island" | No namesake |

**Rejected, keep out:** "Eva Andersson" (common Swedish name; "Eva Andersson-Dubin" already covers the real hits) and "Steven Cohen" (LittleSis has three "Steve Cohen" records, one the congressman; "Steven A. Cohen" already covers the real hits). Transcript misspellings ("Richard Khan", "Virginia Guiffre", "Leo Botstein", "Casey Wassermann") are not aliases either.

**Sweeps re-run (caches from tickets 17/19, offline):**
- `house_oversight_sweep.py --offline`: entities cited 96 → 98 (`jp_morgan` and `little_st_james` gain their first Oversight citations). Every alias-related fuzzy hit is now exact; no new ties, no new false positives. Remaining fuzzy hits are the known non-matches (James Comer, Q Foundation, Michael Miller, Reed Hoffman) and the misspellings above. New citations: `jp_morgan` +8, `little_st_james` +10, `kathryn_ruemmler` +15 (7 transcripts, 8 EFTA documents the majority report cites), `wexner` +1, `bill_barr`, `alberto_gonzales`, `robert_mueller` +1 each (majority report). Only `mentions` changed in `house_oversight_documents.cue`.
- `epstein_exposed_sweep.py --dry-run` and `candidate_sweep.py --dry-run`: output identical before and after.
- Not re-run: `epstein_archive_sweep.py`, `littlesis_enrich.py` (network); `jp_morgan` and `wexner` already hold their archive IDs.
- `check_counts.py --fix`: no figure changed. `just check` passes.
