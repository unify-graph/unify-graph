# 54 — sec_edgar --offline fails on uncached names

Type: task
Status: done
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

## Comments

- 2026-12-10 (mth-remote-session): Done on `ticket/54-sec-offline-cache`. Two causes. (1) Ticket 30 gave `jp_morgan` the aliases "JPMorgan Chase" and "J.P. Morgan Chase" after the last online sweep, and every alias is searched as a name, so `--offline` asked for EDGAR searches the cache never stored and exited. (2) The shared root (`just cache-link`) had no `sec/`, so the run stopped even earlier, on Wikidata. The SEC caches were still in three unlinked worktrees; the copy that reproduces `sec_ids.cue` was copied (not moved) into the shared root. Fix: with `--offline`, an uncached search is skipped with a warning, an uncached submissions record or Wikidata claim counts as unknown, and Wikidata claims are read from every cached chunk (newest wins per QID). Accepted and confirmed CIKs are kept as before; no new CIK (EDGAR-only, or Wikidata-checked against an incomplete search) is written while a search, the ticker list or the entity's Wikidata claims are missing (it goes to "needs human"). Offline, the header date is the newest cache file read. `sweep()` is split out of `main()`; `just sec-test` (in `just check` and CI) runs it on a synthetic cache missing names. `--offline` against the shared cache reproduces `forgejo/main`'s `sec_ids.cue` byte for byte, warning about the two jp_morgan aliases. Not run online.
