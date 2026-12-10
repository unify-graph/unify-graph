# 58 — OpenSanctions review queue for the ticket 51 entities

Type: task
Status: ready-for-agent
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
