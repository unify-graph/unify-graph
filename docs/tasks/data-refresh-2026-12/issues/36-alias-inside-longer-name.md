# 36 — Alias matched inside a longer organisation name

Type: task
Status: claimed
Claimed-by: mth-remote-session (2026-12-10; was ready-for-agent)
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
