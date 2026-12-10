# 54 — sec_edgar --offline fails on uncached names

Type: task
Status: claimed
Claimed-by: mth-remote-session (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Found by ticket 42's agent: `python3 -I scripts/sec_edgar.py --offline` fails on `forgejo/main`, because no SEC cache entry exists for "JPMorgan Chase". The offline mode should rebuild `sec_ids.cue` from the cache plus `reconcile_review.sec`, and never need the network.

- Find why the name is looked up offline. It may be a new alias (ticket 30 added aliases such as "JPMorgan Chase"), so the search now asks for a name the cache never stored.
- Offline mode must skip uncached names with a warning, keep confirmed IDs from `reconcile_review.sec`, and never drop an accepted CIK.
- Add a test with a cache missing one name.

## Done when

- `sec_edgar.py --offline` succeeds against the shared cache (`just cache-link`) and reproduces today's `sec_ids.cue` byte for byte
- A missing cache entry warns rather than failing
- `just check` passes
