# 36 — Alias matched inside a longer organisation name

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Found during ticket 18's review (2026-12-09). The exact-name matching that the sweeps share matches a person's name or alias when it is only part of a longer proper name. The case seen: the alias "Melinda Gates" matches inside "Bill and Melinda Gates Foundation", the organisation's name. The Senate Finance report (SFC-wyden-report-2026-08-04, p.43) and the Staley transcript (HOC-staley-2026-07-24) contain only the foundation's name, yet each was recorded as a `doc:*` extraction for a person candidate. That candidate's ADR-004 rule 2 count was inflated by one, and the review sheet had to catch it by hand.

Where the match happens:
- `scripts/candidate_sweep.py`, `TokenIndex.has()`: document corroboration (ADR-011) looks for the name's tokens anywhere in the normalised token stream. The only guard is a generational suffix (Jr/Sr) after the name.
- `scripts/house_oversight_sweep.py`, `match_text()` / `ngrams()`: entity mentions come from 1–4-token n-grams of the same stream. An entity or alias n-gram inside a longer name ("… Gates Foundation") counts as a mention. This one is not hit today: `bill_gates` is in the HOC documents in its own right. But it hits as soon as an entity's name or alias sits inside an organisation name the documents use.

Wanted:
- A guard: a name match does not count when it is immediately followed by an organisation head word ("Foundation", "Trust", "Fund", "Institute", "Group", "Inc", "LLC", "Corp", "Bank", …) or is part of a "X and Y Z Foundation"-style name. Keep the list small and explicit. Do not add fuzzy logic. Apply it in one place both sweeps use (`scripts/_match.py`, or a helper that both import).
- A regression test: "Bill and Melinda Gates Foundation" does not match the alias "Melinda Gates", and "Melinda Gates said" does. Add it to `_match.py --selftest` or to a unittest wired into `just check`.
- Re-run both sweeps offline (`candidate_sweep.py --date <same day>`, `house_oversight_sweep.py --offline`). Report the `doc:*` extractions and mentions that drop. A drop is not a new extraction source, so reviewed candidates stay as they are.

### Related case: an honorific makes an exact match look ambiguous

Also found while applying ticket 18. `house_oversight_sweep.py` builds a `Matcher` over the document's n-grams with `ident = the n-gram`. `_match.normalize()` strips honorifics, so the n-grams "mr jamie dimon" and "jamie dimon" both normalise to the key "jamie dimon". They are two records under one key, so `match_one()` reports a tie and the entity is left out of `mentions`. HOC-staley-2026-07-24 names Jamie Dimon four times ("Mr. Jamie Dimon" once) and still records no mention. Harry Beller is missing from HOC-kahn-2026-03-11 the same way.

An offline count over the 21 cached Oversight texts (2026-12-09) found 15 entities losing 35 document mentions this way, among them `epstein` (9), `maxwell` (9) and `lesley_groff` (3). Fix: give n-gram records a shared identity per normalised key, or dedupe the n-grams by normalised form before indexing. Add a regression test for "Mr. Jamie Dimon … Jamie Dimon" and re-run the sweep. The added mentions are expected: list them in Comments.

## Done when

- Both guards exist, each with a regression test run by `just check`
- Both sweeps re-run offline; the changed extractions and mentions are listed in Comments
- `just check` passes

## Comments

### 2026-12-10 — implemented (branch ticket/36-matcher-guards)

Guards:
- `scripts/_match.py`: `ORG_HEADS` (foundation, trust, fund, institute, group, inc, llc, ltd, corp, corporation, bank, plc, lp; `co` left out because "co-chair" normalises to "co chair") and `ends_name()`, the one predicate for "a name may end here": no generational suffix next and, for a person, no organisation head word next. A name that itself ends in a head word is not cut short. `name_at()` calls it, so `TokenIndex.has` (doc:house_oversight, doc:senate_finance, the DugganUSA check) and `_doj_ocr.scan_rows` (doc:doj_ocr) all get the guard.
- `doc_tokens()` now splits a possessive off as its own token "s" instead of deleting it, so "Epstein's bank accounts" is not read as "Epstein Bank". `house_oversight_sweep.depossess()` does the same.
- `scripts/house_oversight_sweep.py`: `ngrams()` calls `ends_name()` (its duplicate suffix set is gone). `match_text()` matches people against n-grams cut with the head-word guard and other entities against n-grams without it ("Barclays Bank" still names `barclays`). n-gram records share one identity per normalised key (`ident=normalize`), so "Mr. Jamie Dimon … Jamie Dimon" is one name, not a tie.
- Tests: `scripts/test_match.py` (11 cases: Foundation miss, "said" hit, possessive, Jr unchanged, org name ending in a head word, doj-ocr row scan, the same pair through `match_text`, the organisation entity, the honorific tie). New recipe `just match-test` runs it plus `_match.py --selftest`; added to `just check` and the Forgejo workflow.

Re-runs (offline, 2026-12-09 caches). Before = unmodified forgejo/main code on the same local state. The before runs reproduced the committed files byte for byte, so the differences below come from this change.

`house_oversight_sweep.py --offline`: mentions 585 → 613, citations 578 → 606. 28 added across 11 entities and none dropped. The head-word guard changes nothing in the 21 HOC texts. All 28 come from the honorific tie fix: 34 tied (doc, entity) pairs before and 0 after, and 6 of those were already mentions (e.g. the transcript's own witness).
- `epstein` +9: band, bill-clinton, groff, hillary-clinton, indyke, kahn, maxwell, noel, wexner
- `maxwell` +8: band, barr, bill-clinton, gates, hillary-clinton, indyke, kahn, wexner
- `harry_beller` +2: indyke, kahn
- `lesley_groff` +2: indyke, lutnick
- `bill_gates` +1: kahn
- `ehud_barak` +1: indyke
- `jack_scarola` +1: bill-clinton
- `jamie_dimon` +1: staley
- `richard_kahn` +1: indyke
- `sarah_kellen` +1: indyke
- `woody_allen` +1: ruemmler

(document IDs are `HOC-<name>-<date>`). No other document field changed.

`candidate_sweep.py --date 2026-12-09 --doj-ocr`: pending 1915 → 1915. pending_ge2 1390 → 1389. Strong / weak_only (queue ranking) 162 / 1753 → 162 / 1753. Sweep stats: extraction.doc:senate_finance 5 → 4, extraction.doc:doj_ocr 1463 → 1462, extraction.doc:house_oversight 156 → 156.
- One reviewed (rejected) hashed record: the sweep finds it in 1 fewer doc:senate_finance document and 1 fewer doc:house_oversight document (head-word guard). The record is reviewed, so it stays as it is in candidates.cue.
- `sha256:b3e63d89e…` (pending): doc:doj_ocr dropped (name followed by "Inc"), 2 → 1 extractions.
- `sha256:cf167d2f1…` (pending): doc:doj_ocr value changed. The old EFTA row had the name followed by "Group"; another row still matches.
- `carla_bruni` (pending): doc:doj_ocr EFTA01776919 → EFTA01797939. The old row reads "Carla's Bruni best friend", which the possessive split no longer joins into the name. This is a side effect of the possessive change, not the head-word guard.
No status changed and no key was added or removed.
- `sha256:b3e63d89e…`: the old row has the name, a space, then "Inc". `sha256:cf167d2f1…`: the name, a line break, then "Group". The second may be a letterhead or a signature line rather than an organisation's name. That candidate still has another doj_ocr hit.

Review (standards + spec):
- Fixed: `person` is keyword-only in `ends_name()` and `ngrams()`. Before, the two defaults were opposite. `split_possessive()` and `is_person()` now live in `_match`, and the oversight sweep no longer has its own copies.
- Known limits, left as they are (no fuzzy logic):
  - Tokens carry no case or punctuation, so a head word that starts the next sentence ("… Maxwell. Trust was …") also cuts the name. That gives a miss, never a false match. The re-runs above show no such case.
  - A filler word between the name and the head word is not guarded: "X Family Foundation", or "X VI Foundation" (VI is not a generational suffix in SUFFIXES).
  - The guard also reaches the DugganUSA check (`corroborate_duggan`). That was re-run from cache only: 6 cached, 0 fetched, the same 6 duggan_usa extractions as before.
- Splitting people from other entities in `match_text` means one key that names both a person and an organisation now gives two matches instead of a tie. No such key exists today.

Re-checked after rebasing on forgejo/main 35d51ce: both sweeps reproduce the committed files byte for byte. `python3 -I scripts/check_counts.py --fix` changed nothing. `just check` passes.
