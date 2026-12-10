# 55 — Refresh doj-rescan mirror for newly registered EFTA documents

Type: task
Status: done
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Found by ticket 42's agent: `documents_mirror.cue` (ticket 21) covers 289 registered EFTA documents, but 410+ are registered now. Tickets 19, 20, 24, 25 and 32 added EFTA stubs after the mirror ran.

- Re-run `scripts/doj_rescan_mirror.py` against the pinned manifest in the shared cache, so every registered EFTA ID gets `mirror.sha256` and `snapshot`, or is listed as not in the manifest.
- Decide whether `just check` should fail (or warn) when a registered EFTA document has no mirror entry and the manifest has one, so this can't drift again.
- Facts only (ADR-010): hashes and dates, with attribution to doj-rescan.

## Done when

- Every registered EFTA document is mirrored or explained in Comments
- A check (failing or warning, decided in the ticket) catches future drift
- `just check` passes

## Comments

### 2026-12-10 — done

**Refresh.** The mirror was already current: ticket 50 (646d964) re-ran `doj_rescan_mirror.py` after this ticket was filed. I re-ran it against the pinned `hashes-2026-09-14` asset (sha256 `16807fed…15b7`, checked by the script; copied into the shared cache `~/.cache/unify-graph/doj-rescan/` from another worktree's `.cache`, no re-download). Output is byte-identical to the committed `documents_mirror.cue`, and two runs are byte-identical to each other.

| | before (646d964) | after |
|---|---|---|
| Manifest rows | 1,393,164 | 1,393,164 |
| Registered EFTA documents | 410 | 410 |
| Mirrored (`sha256` + `snapshot`) | 406 | 406 |
| `removed_from_origin: true` | 1 (EFTA02756508) | 1 |
| Not in the manifest | 4 | 4 |
| Skipped (502 / `too_large`) | 0 | 0 |

All 410 are mirrored (405 with `sha256`, 1 with `removed_from_origin` only) or not in the manifest.

**Not in the manifest (4).** EFTA numbers are page-level Bates stamps and each manifest row is named after its file's first page. No hash was copied across.
- `EFTA00013505`, `EFTA00027289`: see ticket 21 ([INFERRED] pages of `EFTA00013503` and `EFTA00027268`).
- `EFTA00128289` (house_oversight_documents.cue:309): no row. The neighbouring rows are `EFTA00128267` (DataSet 9, HTTP 200, 2,986,504 bytes) and `EFTA00128333`. [INFERRED] It is a page of `EFTA00128267`.
- `EFTA02731862` (house_oversight_documents.cue:363): no row. The neighbouring rows are `EFTA02731852` (DataSet 12, HTTP 200, 786,042 bytes) and `EFTA02731941` (HTTP 404). [INFERRED] It is a page of `EFTA02731852`. It is above EFTA02731783, so it falls in the Court Records range covered by the README's URL caveat (ticket 21).

**Drift check: fail, skip when the manifest isn't cached.** `just check-mirror` (in `just check` and in `.forgejo/workflows/check.yml`) runs `doj_rescan_mirror.py --check`. It regenerates in memory and fails when `documents_mirror.cue` differs. That covers a registered EFTA ID that the manifest has but the mirror lacks, a stale entry for an ID that is no longer registered, and stale header counts. It names the IDs and the re-run command. It reuses the generator, so IDs whose manifest status is 502 or `too_large` (no mirror fact by design) don't trip it. Why fail rather than warn: the fix is one deterministic command against a pinned input, and a warning is how 289 → 410 drifted unnoticed. It never fetches. Without the cached manifest (CI has none) it prints a note and passes; with a cached manifest whose digest is wrong it fails. Cost about 4 s locally.

**Verified.** Deleting the `EFTA00007097` mirror line made `just check-mirror` exit 1 with `missing mirror entry: EFTA00007097` (reverted with `git checkout`). A truncated manifest under a temporary `UNIFY_CACHE_DIR` exited 1 on the digest; an empty `UNIFY_CACHE_DIR` skipped with exit 0. The GENERATED header and the SRC-022 `script`/`overlays` listing are unchanged, and `just check` passes.
