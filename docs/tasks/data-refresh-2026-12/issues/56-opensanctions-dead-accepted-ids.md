# 56 — OpenSanctions accepted IDs that 404 publicly

Type: task
Status: claimed
Claimed-by: mth-peaceful-walrus (2026-12-10; was ready-for-agent)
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
