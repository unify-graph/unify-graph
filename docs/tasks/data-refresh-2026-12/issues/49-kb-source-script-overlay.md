# 49 — .kb rule: each source names its script and overlay

Type: task
Status: claimed
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: 48

Spec: [spec.md](../spec.md)

## What

Split from 46 (retro). `.kb/sources.cue` `#Source` records file, role, status and licence, but not which script sweeps a source or which root `.cue` overlays it writes, so nothing catches a source whose script was renamed or whose overlay was dropped.

- Add `script?` and `overlays?: [...string]` to `#Source` and fill them for every source.
- Decide the exemptions: deferred sources (SRC-012 Palm Beach Clerk, SRC-015 OPR/OIG), subsets tagged on another source's documents (SRC-006 grand jury on SRC-001), and defunct sources with a frozen overlay but no live script (SRC-002). A CUE rule can require the fields for active sources unless an exemption field says why.
- Existence of the named files needs a Python check (CUE can't see the filesystem): add it to `just check` (or to `kb-vet`).

Why split: the exemption rule is a design decision, and the overlay names should use ticket 48's headers as the cross-check.

## Done when

- Every active source names its script and overlays, or states its exemption
- The check fails when a named script or overlay doesn't exist
- `just check` passes
