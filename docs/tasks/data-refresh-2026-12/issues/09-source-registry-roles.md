# 09 — Source registry roles

Type: task
Status: ready-for-agent
Blocked by: 08

Spec: [spec.md](../spec.md)

## What

Implements ADR-005, ADR-006 and ADR-008 in `.kb/sources.cue`.

- Add `role`, `status`, `licence` and `attribution?` to every entry, as in spec § Source registry. If `ext.#SourceFile` is closed, define a local `#Source: ext.#SourceFile & {...}` wrapper in package `kb`. Don't edit the vendored kg types.
- Roles:
  - SRC-001: evidence
  - SRC-002: id_overlay, **defunct**. Add the Wayback 2026-02-15 capture URLs as provenance (see `docs/new-releases-2026-12-research.md`).
  - SRC-003: id_overlay + candidate_feed
  - SRC-004: id_overlay + candidate_feed, licence CC BY-NC-SA 4.0, attribution line
  - SRC-005: evidence
  - SRC-006: evidence (a subset of SRC-001; see ticket 20)
  - SRC-007: evidence
  - SRC-008, SRC-009, SRC-010: id_overlay
  - SRC-011: evidence + id_overlay
  - SRC-012..021: as listed in ADR-006
- ADR-009: SRC-004 and SRC-008 licence notes say "internal use; publish IDs only". The SRC-004 description states v6 is leads-only and v3-era IDs stay.
- Register SRC-022 `rhowardstone/doj-rescan` SHA-256 manifest, role mirror.
- Fix stale descriptions: "132" → current count; rhowardstone "524 entities" → "606 curated entities, 1,614-person registry (v6, 2026-11-22)".
- Add a SRC-004 attribution line to the site's sources/about text.

## Done when

- Every `_sources` entry has role, status and licence
- SRC-022 registered
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
