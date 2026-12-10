# 42 — Shared cache directory

Type: task
Status: done
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Sweep caches (`.cache/oversight` PDFs and text, `exposed`, `senate-finance`, `rhowardstone`, `duggan-names`, `doj-ocr`) live per worktree. On 2026-12-09 several steps went into finding and copying them, and the 0.63 GB DOJ text exists twice.

Read the cache root from a setting (default `~/.cache/unify-graph`) in every script that uses `.cache/`, keep `.cache/` as a fallback symlink for compatibility, and add `just cache-status` listing each cache with size, date and pin check.

## Done when

- Every sweep reads the shared root; two worktrees share one copy
- `just cache-status` lists the caches
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).

**2026-12-10:** done on branch `ticket/42-shared-cache-dir`.

- `scripts/_cache.py` resolves the root: `$UNIFY_CACHE_DIR`, default `~/.cache/unify-graph`, created mode 700. Every script that used `.cache/` now calls `_cache.cache_dir(name)`: `_doj_ocr`, `_duggan_client`, `candidate_sweep`, `courtlistener_sweep`, `doj_rescan_mirror`, `epstein_exposed_sweep`, `faa_registry`, `house_oversight_sweep` and `sec_edgar`. Three `relative_to(REPO)` messages, which would have raised once the cache left the repo, now print `~/…`. Generated headers still say `.cache/<name>/`.
- `just cache-link` merges a worktree's real `.cache/` into the root file by file. A missing file is moved. A byte-identical file is removed, the only deletion. A differing file goes to `conflicts/<worktree>-<time>/`. `.cache` is linked only once the worktree's copy is empty. A link to another worktree's `.cache` is left alone (exit 1). The command is idempotent. Until a worktree is linked, a script whose cache exists only there uses it and warns, so nothing re-fetches silently. When the root already has that cache, it warns that the worktree's copy is not used. `.gitignore` now says `.cache` (no slash), so the symlink is ignored too.
- `just cache-status` prints size, files, newest date and a pin check. The checks: doj-ocr `PINS`, doj-rescan `DIGEST`, the Oversight load-file sha256, and the exposed/rhowardstone sidecar sha256. It exits 1 on a mismatch. Docs: `docs/agents/shared-cache.md`. The docs also warn against running the same sweep in two worktrees at once: `faa/extract/` and the `.part` downloads are now shared. Tests: `just cache-test` (13 tests, temp dirs), added to `just check` and the Forgejo workflow.
- **What moved:** nothing. This worktree had no `.cache`, so `cache-link` created an empty `~/.cache/unify-graph` (mode 700) and linked it.
- Verification used a scratch root (copies, mode 700) as `UNIFY_CACHE_DIR`. `cache-status` passed every pin: doj-ocr (17 files), doj-rescan, Oversight load file, exposed, rhowardstone. These offline or cached runs gave byte-identical outputs: `courtlistener_sweep --offline`, `house_oversight_sweep --offline`, `epstein_exposed_sweep`. `candidate_sweep` paths resolve to the root and `verify_cache` passes. The sweep itself was not run, because it needs the real names file. `doj_rescan_mirror` and `faa_registry` produced diffs, but the forgejo/main versions of the scripts produce the same output on the same cache. The causes: `documents_mirror.cue` is stale (now 410 registered EFTA against 289 in the file), and FAA's "Retrieved" date is the run date. Both were reverted, not committed. `sec_edgar --offline` fails on a missing efts entry ('JPMorgan Chase') in every SEC cache and in the union of all three, with the old script too.
- A scratch merge of the three worktree SEC caches gave 108 moved files, 154 duplicates removed and 31 conflicts (re-fetches of the same query at different times). The conflict path works on real data.

**Other worktrees' caches (not touched; run `just cache-link` in each after merging main).** Sizes are from `du`. `adr-graph-size/.cache` is a symlink to `agent-a86419…/.cache`, so it is not a copy. The two real doj-ocr copies are `a08deaf` and `a86419`.

| Worktree | Total | Caches |
|----------|------:|--------|
| agent-a08deaf0acfcd91ba | 661M | doj-ocr 602M, oversight 57M, duggan-names 2.0M, rhowardstone 420K, exposed 364K, senate-finance 156K |
| agent-a86419cbfcce347b1 | 660M | doj-ocr 602M, oversight 56M, duggan-names 2.0M, rhowardstone 420K, exposed 364K, senate-finance 156K |
| agent-ad9041b6c12126263 | 467M | faa 467M |
| agent-a9540f8cc73d4bb08 | 73M | oversight 56M, venv 18M, hold (empty) |
| agent-a852c7eae2c0df67e | 65M | doj-rescan 65M |
| private-outreach-notes | 59M | oversight 56M, duggan-names 2.0M, rhowardstone, exposed, senate-finance |
| agent-aed5edfecccd36a2c | 58M | oversight 57M, courtlistener 312K, rhowardstone, exposed, senate-finance |
| ticket-30-aliases | 57M | oversight 56M, courtlistener 312K, rhowardstone, exposed, senate-finance |
| agent-a7bb2652fa2748686 | 56M | oversight 56M (holds `HOUSE_OVERSIGHT_009.csv`) |
| ticket-25-courtlistener | 24M | venv 18M, courtlistener 6.0M |
| agent-a8c0c517c2dbd32b8 | 22M | sec 22M |
| agent-adb5a53b904e305ae | 22M | sec 22M |
| ticket-29-littlesis-review | 21M | sec 21M |
| agent-a70f7acbd67f8ac2f | 5.9M | oversight 4.7M, courtlistener 312K, rhowardstone, exposed, senate-finance |
| agent-aec23d9bedb932c4f | 5.6M | senate-finance 5.6M |
| agent-aa4020445165a2779 | 788K | rhowardstone 420K, exposed 364K |
| agent-a170657501782928f | 460K | courtlistener 456K |
| agent-a204fb3d2f1042e2f | 368K | exposed 364K |
| agent-ac9ed0167bc5a2995 | 8K | senate-finance (empty) |

About 2.3 GB in all. After every worktree is linked, roughly 1.3 GB remains: one doj-ocr, faa, oversight, doj-rescan and sec, plus conflicts. [UNCERTAIN] The second figure is an estimate. It depends on how many Oversight and SEC files differ between copies.

