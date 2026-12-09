# 09 — Source registry roles

Type: task
Status: done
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

## Comments

### 2026-12-09: implemented

- `.kb/sources.cue`: `ext.#SourceFile` is a closed definition, so a local `#Source` embeds it and adds:
  - `role`: a non-empty list of `#SourceRole`
  - `status`: `active` or `defunct`
  - `licence` and `attribution?`
  - for defunct sources, `defunct_since?`, plus `snapshots` and `last_verified`, which are required when `status: "defunct"`

  Entries are typed with `_sources: [_]: #Source`. The vendored kg files are untouched, and nothing references package `creeps` (ADR-003).
- Roles follow ADR-005/006/008.
  - SRC-002 is defunct. Its snapshots are the four 2026-02-15 Wayback `id_` captures (entities, flights, relationships, emails) and the 2026-05-29 capture of the retirement notice. `last_verified` is 2026-02-15.
- The SRC-004 and SRC-008 licences say "Internal use; publish IDs only (ADR-009)". The SRC-004 description says v6 is leads-only and that the v3.0-era IDs stay.
- Attribution lines are on SRC-003, 004, 008, 009 and 022.
- SRC-022 doj-rescan is registered as a mirror (release hashes-2026-09-14, 1,393,164 rows).
- Stale counts are fixed against the 2026-12-09 graph of 135 entities:

  | Source | New count |
  |---|---|
  | OpenSanctions | 59/135 |
  | Wikidata | 115/135 |
  | LittleSis | 86/135 |
  | DugganUSA | 313 citations across 121/135 (counted in `duggan_evidence.cue` only) |
  | rhowardstone | "606 curated entities, 1,614-person registry (v6, 2026-11-22)" |
  | Epstein Exposed | 1,850 persons |

- Licences that no file in the repo records are written as "unverified". **A human needs to check these:**
  - SRC-002
  - SRC-007 DugganUSA
  - SRC-009 LittleSis
  - SRC-011 CourtListener terms
  - SRC-020 MuckRock site terms
  - SRC-022 doj-rescan
- `site/index.html`: the about panel has the SRC-004 attribution line, with the same wording as `attribution`.
- `docs/sources/README.md`: new SRC-022 row, updated "not registered yet" note, and "Adding a source" now points at `#Source`.

Verification:

- `mise exec -- cue vet ./...` passes.
- `(cd .kb && mise exec -- cue vet -c=false .)` passes.
- `mise exec -- ./build.sh` exits 0. `.venv` is absent, so the NetworkX steps were skipped as usual.
- `cd .kb && mise exec -- cue export . -e _sources` gives 22 entries, all with role, status and licence. Only src002 is defunct.
- Negative checks against `#Source` were run from a temporary file, since removed. Each of these fails as expected:
  - an unknown field
  - an empty `role`
  - an unknown role value
  - a defunct entry without snapshots
  - an entry without a licence
