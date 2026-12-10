# 52 — Review the OpenSanctions queue (10 candidates)

Type: task
Status: claimed
Claimed-by: mth-peaceful-walrus (2026-12-10; was ready-for-human)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Split from 50. `opensanctions_reconcile.py` (2026-12-10, local yente) leaves 10 entities in the review queue (was 5); matches are unchanged at 59. Record a decision for each in `reconcile_review.cue` (`reconcile_review.opensanctions`: confirmed / rejected / none), then re-run `opensanctions_reconcile.py`. The full candidate lists are in the gitignored `scripts/opensanctions_results.json`.

Agent's first read (recommendations, not decisions):

| Entity | Top candidate(s) | Recommendation |
|---|---|---|
| adam_back | "Adam R Black", TX medical exclusions (0.82); flag `qid-not-in-index` for Q348671 | none: a different person |
| adriana_ross | "Adrian Christopher Roos", ZA legislator (0.75), tie | none |
| alfredo_rodriguez | "ALFRED RODRIGUEZ", FINRA actions (0.93), tie | none: a namesake, and nothing links it to Epstein's house manager |
| brad_edwards | "BRIAN EDWARD BRADY", HHS/SAM exclusions (0.77), tie | none |
| jamie_dimon | "Jami R. Dion", SAM exclusions (0.73), tie | none. Dimon himself isn't in the local index (the civic manifest is a subset), so check whether the full dataset has him |
| john_duffy | "John L. Duffy", b. 1933, HHS/SAM exclusions (0.92), tie with "Michael Duffy" | none unless the graph's John Duffy matches that birth date [UNCERTAIN] |
| michael_wolff | Q1630670 "Michael Wolff", b. 1942 (1.00); Q6828101 "Michael A. Wolff" (0.97) | reject Q1630670: the journalist in the graph was born in 1953 [INFERRED from memory, check]. Check Q6828101 |
| paul_morris | "Raymond Paul MORRIS", SAM exclusions (0.92), tie | none |
| steve_cohen | "Steve Chen", SAM exclusions (0.89), tie; flag `qid-not-in-index` for Q590212 | none for these candidates; Q590212 isn't in the local index |
| sultan_ahmed_bin_sulayem | Q840815 "Muhammad ibn Sulayem" (0.78) | none: a different person |

The repeated `qid-not-in-index` and "accepted … is not in the local index (kept)" warnings suggest the local yente index lacks some datasets; worth a look before deciding the Dimon and Cohen rows.

## Done when

- Each of the 10 has a `reconcile_review.opensanctions` entry
- `opensanctions_reconcile.py` re-run; the queue comment in `opensanctions_ids.cue` reads 0 awaiting review
- `just check` passes

## Comments

**2026-12-10 (agent, mth-peaceful-walrus):** all 10 written as `none` in `reconcile_review.opensanctions`, awaiting human approval before merge. Rerun: 59 accepted (+0 −0), 0 for review.

- Michael Wolff the journalist is Q6835425, born 1953-08-27 (Wikidata). Q1630670 is a German philosopher (b. 1942) and Q6828101 an American politician (b. 1945): both rejected.
- Absence was checked on the public opensanctions.org, not just the local index (control: Q22686 returns 200). Dimon (Q922169), Steven A. Cohen (Q590212) and Adam Back (Q348671) all return 404 there, so they are not in OpenSanctions at all, and the local index is not the gap.
- John Duffy: the candidates are an HHS/SAM exclusion (born 1933) and two Wikidata namesakes. Nothing places any of them at JPMorgan.
- Follow-up: the 9 accepted IDs flagged "not in the local index (kept)" also return 404 on opensanctions.org (e.g. epstein Q2904131, sergey_brin Q92764), filed separately.
