# 56 — OpenSanctions accepted IDs that 404 publicly

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Found during ticket 52. `opensanctions_reconcile.py` keeps 9 accepted IDs that are missing from the local yente index ("not in the local index (kept)"). On 2026-12-10 all 9 also returned 404 on the public `opensanctions.org/entities/<id>/`. The control Q22686 returned 200 on both.

barclays `NK-GdUbJjFjtSU2oouiUYGVsk`, epstein `Q2904131`, financial_trust `NK-8FKqCmJHS2gW8FgLPbrwKi`, highbridge_capital `bic-HIGCUS31`, l_brands `usgsa-s4mr3mf51`, liquid_funding `icijol-82004676`, morgan_stanley `bic-MSSPBRS1`, naomi_campbell `Q199369`, sergey_brin `Q92764`.

For each ID, find out whether OpenSanctions merged it into another canonical ID (check the `referents` of candidate entities, or the statements/delta export), whether its dataset left the default collection, or whether it was removed. The 404 page check alone can't tell these apart [UNCERTAIN]. Then either record the new canonical ID as `confirmed`, or reject the dead ID with a reason in `reconcile_review.opensanctions`, and re-run the script.

## Done when

- Each of the 9 resolved (new ID confirmed, or rejected with a reason), or the warning is shown to be a false alarm
- `opensanctions_reconcile.py` re-run shows no "not in the local index (kept)" warnings for an ID that no longer exists
- `just check` passes

## Comments

### 2026-12-10: resolved (branch `ticket/56-opensanctions-dead-ids`)

**Method.** The local yente index is not a subset. Its ES index holds 3,972,895 docs for `default` version `20261210065435-gnr`, against 3,973,475 in the public `default` index.json for the same version. Ticket 52's "civic subset" guess doesn't hold. Checks run on public OpenSanctions sources, with a generic User-Agent and no API key:
- The full public `default` export (`data.opensanctions.org/artifacts/default/20261210065435-gnr/entities.ftm.json`, 2.6 GB, streamed) was grepped for all 9 IDs and for the bare codes `HIGCUS31`, `MSSPBRS1` and `82004676`. There were 0 hits, so no current entity carries any of them as an `id`, a `referent` or a property value. **None was merged into another canonical ID**: a merge keeps the old ID as a referent.
- All 100 `default` deltas listed in `delta.json` (`20261116005306-dcs` … `20261210065435-gnr`) were scanned for the 9 IDs, with 0 hits, and the deltas were checked to hold data. So the IDs were removed before 2026-11-16, and the deltas can't date the removal more precisely.
- OpenSanctions' own `wikidata` dataset export (`20261209134022-eya`) has none of the three person QIDs.
- The public pages `opensanctions.org/entities/<id>/` return 404 for all 9. The controls Q22686, NK-5gNbpjFVDL7QAeVGFynbbo and both new IDs below return 200.
- Replacements were checked against strong identifiers (SEC CIK referent, LEI from Wikidata P1278, QID), never on name alone. The identifiers were checked against the same export and the local ES.

**Per ID:**

| Entity | Old ID | Outcome | Evidence |
|---|---|---|---|
| barclays | NK-GdUbJjFjtSU2oouiUYGVsk | rejected (dead); **confirmed NK-htJBAz4wCHTG2979QPsELY** (Barclays PLC) | New entity has referent `us-sec-cik-0000312069`, the graph's `sec_cik`. Its LEI 213800LBQA1Y9L22JB70 is on Wikidata Q245343. https://www.opensanctions.org/entities/NK-htJBAz4wCHTG2979QPsELY/ |
| morgan_stanley | bic-MSSPBRS1 | rejected (dead; BIC country `BR`, a Brazilian unit anyway); **confirmed NK-erui2AtZpSUo3YB6FYDiiS** | LEI IGJSJL3JD5P30I6NJZ34 (GLEIF referent) is on Wikidata Q334204. [UNCERTAIN] The record carries CIK 0000751478 (EDGAR: MORGAN STANLEY INC/NY), not the graph's 0000895421, and no default entity carries 0000895421. https://www.opensanctions.org/entities/NK-erui2AtZpSUo3YB6FYDiiS/ |
| financial_trust | NK-8FKqCmJHS2gW8FgLPbrwKi | rejected (dead) + `none` | CIK 0001525605, LEI CKK88E24733DTGIKLS94 and Q65356059 are all absent. The only name candidate was Village Bank and Trust Financial Corp, a namesake. |
| highbridge_capital | bic-HIGCUS31 | rejected (dead), no `none` | Q5757840 and CIK 0000919185 are absent and the name search is empty. `none` was left off so that the exact-QID path can re-add it if it appears. |
| l_brands | usgsa-s4mr3mf51 | rejected (dead) + `none` | CIK 0000701985, LEI GR3KVMWVCR54YWQNXU90 and Q931354 are absent. Searches for "L Brands", "Bath & Body Works" and "Limited Brands" find only namesakes (L. Richardson Brands Company, SAM exclusions). |
| liquid_funding | icijol-82004676 | rejected (dead), no `none` | It was an ICIJ Offshore Leaks enrichment entity, kept only while linked to a target. Last archived 2026-06-12: http://web.archive.org/web/20260612210625/https://www.opensanctions.org/entities/icijol-82004676/ |
| epstein | Q2904131 | rejected (dead) + `none` | Absent from default and from the `wikidata` dataset export. With the FINRA namesake already rejected, the name search finds nothing. |
| naomi_campbell | Q199369 | rejected (dead) + `none` | Absent from default and from the `wikidata` export. She was included only as a Wikidata associate of a Russian PEP (archived 2024-04-26: http://web.archive.org/web/20240426130845/https://www.opensanctions.org/entities/Q199369/). |
| sergey_brin | Q92764 | rejected (dead) + `none` | Absent from default and from the `wikidata` export. |

Every rejection reason reads "dead, lift if it returns", not "wrong entity".

**Re-run** (`opensanctions_reconcile.py` against local yente `20261210065435-gnr`): 52 accepted (+0 −7; barclays and morgan_stanley changed ID under `confirmed`), 0 warnings. No "not in the local index (kept)" line remains. The `opensanctions_ids.cue` diff is exactly the 9 entities above plus the header count. The queue went from 10 to 19 because of 9 entities that ticket 51 (41f838b) added after ticket 52's run (brice_gordon, david_mitchell, martin_weinberg, noam_chomsky, paul_barrett, richard_barnett, steve_hanson, tazia_smith, vahe_stepanian). None of them came from this ticket; they are left for review in ticket 52 or later. `just check` passes.
