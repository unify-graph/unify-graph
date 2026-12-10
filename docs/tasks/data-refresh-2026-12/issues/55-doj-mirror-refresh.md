# 55 — Refresh doj-rescan mirror for newly registered EFTA documents

Type: task
Status: claimed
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
