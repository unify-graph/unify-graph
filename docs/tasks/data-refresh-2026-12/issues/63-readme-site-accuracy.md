# 63 — README and site copy accuracy pass

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Rewrite README.md and the public site's copy (site/*.html: intro, view descriptions, captions, about/method text) so every statement matches the data, the registered sources and the ADRs after the December 2026 refresh. Figures stay in the forms `scripts/check_counts.py` verifies. Remove stale claims (old counts, the dropped size target, removed features, old deployment notes, open-ticket references).

## Done when

- README and site copy match the data, sources and ADRs as of 2026-12-10.
- `python3 -I scripts/check_counts.py` passes, the privacy scan reports 0, and `just check` passes.
