# 21 — DOJ rescan mirror

Type: task
Status: done
Blocked by: 09, 10, 13

Spec: [spec.md](../spec.md)

## What

ADR-006 mirror role, SRC-022. Use the `rhowardstone/doj-rescan` SHA-256 manifest (2026-09-14, ~1.39M rows) to:

- fill `#Document.mirror` (`sha256`, `snapshot`) for every registered EFTA document found in it;
- set `removed_from_origin: true` where the manifest shows a file DOJ no longer serves;
- write the result to `documents_mirror.cue` (generated).

The manifest is CC BY-NC-SA if it sits under the same licence; we store only hashes and dates (facts). Confirm the manifest's own licence and record it in SRC-022. A mirror never adds citations or IDs.

## Done when

- Mirror fields on registered EFTA documents; the count of removed documents recorded in Comments
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — done

`scripts/doj_rescan_mirror.py` (run with `python3 -I`) writes `documents_mirror.cue` (package creeps, generated, keys sorted). It fetches the release asset `doj-rescan-hashes-2026-09-14.csv.gz` into `.cache/doj-rescan/` (gitignored), refuses it unless its SHA-256 is the pinned release digest `16807fed…15b7`, and parses it only as CSV. Values are checked before they reach CUE: keys must match `EFTA\d{8}` and hashes `[0-9a-f]{64}`. The registered set is exported from every `*.cue` except `documents_mirror.cue`, so a stale mirror entry can't keep an ID alive and a mirror never adds documents, citations or IDs. Two runs gave byte-identical output. `just check` passes with 0 mismatches. `len(documents)` is still 309.

Per document: `sha256` (HTTP 200 rows only) and `snapshot: "hashes-2026-09-14"` (the release tag). `url` is not set: the release CSV has no URL column, so any URL would be one we built ourselves.

**Counts**

| | |
|---|---|
| Manifest rows | 1,393,164 (no duplicate EFTA IDs) |
| Registered EFTA documents | 289 (of 309 documents) |
| Mirrored (`sha256` + `snapshot`) | 287 |
| `removed_from_origin: true` | 0 |
| Registered but not in the manifest | 2 |

**`removed_from_origin`.** The manifest does record it: `status` is DOJ's HTTP status at scan time (200, 404 for 4,901 rows, 502 for 1 row, `too_large` for 5 rows). The script sets `removed_from_origin: true` only on 404 and leaves it unset otherwise. 502 and `too_large` rows would get no mirror fields at all. All 287 matched registered documents were HTTP 200, so none are flagged. Caveat from the repo README: an earlier run (June 2026) reported the Court Records files above EFTA02731783 as 404 only because it tried the wrong URL. The manifest now carries their real URLs. So a 404 means "not served at that URL at scan time", not proof that DOJ withdrew the file.

**Not in the manifest (2).** EFTA numbers are page-level Bates stamps and each file is named after its first page, so a cited page can sit inside an earlier file. No hash was copied across.
- `EFTA00013505` (Lutnick, people.cue:564): no row. [INFERRED] It is a page of `EFTA00013503` (the next row is `EFTA00013506`).
- `EFTA00027289` (Bannon texts, people.cue:487): no row. [INFERRED] It is a page of `EFTA00027268` (1.49 MB; the next row is `EFTA00027290`).

A follow-up could re-key these citations to the file's first page, but that is a citation change and out of scope for a mirror.

**Licence (SRC-022).** It is not CC BY-NC-SA. No licence is declared anywhere: the GitHub API returns `license: null`, the repo has no LICENSE file (contents: `.github`, `README.md`, `get_cookies.py`, `manifest.csv`, `merge_results.py`, `rescan.py`), and the README and the release notes don't mention one (checked 2026-12-09). We store only the SHA-256, the HTTP status (as `removed_from_origin`) and the release tag. These are facts that anyone can reproduce by hashing the files justice.gov serves. [UNCERTAIN] Under ADR-009, publishing hashes taken from a compilation with no licence looks defensible because they are reproducible facts, but the maintainer should confirm (ticket 26).

I did not edit `.kb/sources.cue`. Proposed SRC-022 changes:

- `licence: "none declared (GitHub license null, no LICENSE file, README and release notes silent; checked 2026-12-09). We publish only SHA-256, HTTP status and the release tag: facts reproducible by hashing the DOJ files"`
- `description`: the column list is wrong. The release has 8 columns: `efta, dataset, status, content_length, actual_bytes, sha256, content_type, last_modified`. It also has 6 "other" rows (1 × 502, 5 × `too_large`).
