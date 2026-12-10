# 58 — OpenSanctions review queue for the ticket 51 entities

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Ticket 52 emptied the OpenSanctions review queue, but ticket 51 promoted 16 new entities afterwards. After ticket 56's re-run (2026-12-10, against the local yente `default` index), `opensanctions_reconcile.py` queues 9 of them for review:

`brice_gordon`, `david_mitchell`, `martin_weinberg`, `noam_chomsky`, `paul_barrett`, `richard_barnett`, `steve_hanson`, `tazia_smith`, `vahe_stepanian`.

Decide each one the way ticket 52 did. Record `confirmed` (only on an identifier match or a clear same-person match: birth date, role, nationality), `rejected` for namesakes, or `none` in `reconcile_review.opensanctions`. Check absence on the public opensanctions.org as well as the local index. Then re-run the script and confirm the queue is empty.

OpenSanctions is CC BY-NC (ADR-009/010): publish IDs only, never properties. Keep notes about non-public people neutral. The privacy scan (ticket 39) runs on commit.

## Done when

- All 9 decided in `reconcile_review.opensanctions`; the review queue is empty after a re-run
- `just check` passes (incl. the privacy scan)

## Comments

### 2026-12-10: decided (branch `ticket/58-opensanctions-queue-51`)

**Method.** As ticket 52: candidates from the local yente `default` index (`20261210065435-gnr`), then absence checked on the public opensanctions.org search page and on `opensanctions.org/entities/<id>/` (generic User-Agent, no API key; control Q22686 returns 200). For the public figures, Wikidata was searched for the person's own item, and any item found was checked on both indexes. Only IDs are published.

| Entity | Outcome | Evidence |
|---|---|---|
| brice_gordon | `none` | Public search empty: https://www.opensanctions.org/search/?q=Brice+Gordon. Candidates (Q5585684, Q4978247, a CA medical exclusion) are namesakes. |
| david_mitchell | rejected Q5237629, Q5235468, `usplum-f0e986da…`; `none` | Q5237629 is a UK Conservative MP (1928-2014), Q5235468 a Canadian politician (b. 1954), the Plum Book entry a NASA senior advisor with nothing linking it to Mitchell Holdings. No Wikidata item found for the businessman. https://www.opensanctions.org/search/?q=David+Mitchell |
| martin_weinberg | `none` | The attorney is Wikidata Q128797314 (b. 1946); https://www.opensanctions.org/entities/Q128797314/ returns 404, and so does local yente. Public search is empty: https://www.opensanctions.org/search/?q=Martin+Weinberg |
| noam_chomsky | **confirmed Q9049** | Same person: the American linguist and MIT professor, born 1928-12-07, the only candidate (score 1.0). https://www.opensanctions.org/entities/Q9049/ (200) |
| paul_barrett | rejected Q7149243; `none` | Q7149243 is a British singer and manager (1940-2019). No Wikidata item found for the J.P. Morgan banker; the other candidates are SAM/NY exclusion namesakes. https://www.opensanctions.org/search/?q=Paul+Barrett |
| richard_barnett | rejected Q104742053, `us-finra-richard-a-barnett`; `none` | Q104742053 is a January 6 participant. Nothing links the FINRA entry to the butler. https://www.opensanctions.org/search/?q=Richard+Barnett |
| steve_hanson | `none` | No Wikidata item found for the B.R. Guest restaurateur. Public search for "Steve Hanson" and "Stephen Hanson" is empty: https://www.opensanctions.org/search/?q=Steve+Hanson. Q108743717 and Q16193144 are state legislators with a different surname. |
| tazia_smith | `none` | Public search empty: https://www.opensanctions.org/search/?q=Tazia+Smith. The FINRA candidates have a different first name. |
| vahe_stepanian | rejected `am-hetq-10449`, Q4442021; `none` | am-hetq-10449's surname is Tsaturyan (Stepan is the patronymic). Q4442021 is an Armenian justice minister (b. 1948). Public search is empty: https://www.opensanctions.org/search/?q=Vahe+Stepanian |

**Re-run** (`opensanctions_reconcile.py`, local yente): 53 accepted (+1 −0), 0 for review, 0 warnings. The `opensanctions_ids.cue` diff is exactly: the header count (52→53 matched, 9→0 awaiting review), `noam_chomsky: Q9049` plus its note, and the REJECTED/NONE comment lines for the other eight entities above.
