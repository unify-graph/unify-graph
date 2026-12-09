# 21 — DOJ rescan mirror

Type: task
Status: ready-for-agent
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
