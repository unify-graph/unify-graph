# 45 — NetworkX figures in check

Type: task
Status: claimed
Claimed-by: skills-setup-todo (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`check_counts.py` reports 5 figures (communities, entity mismatch count, community-0 sentence) as warnings because they come from `scripts/analyze.py`, not CUE. After ticket 18 they were updated by hand, and dropping two links at merge may have left them stale.

When `.venv` is present, run `analyze.py` in `check` and turn those warnings into errors; without it, keep the warnings. Re-run it now and fix the published figures.

## Done when

- With `.venv`, a stale NetworkX figure fails `just check`
- The current figures match `analyze.py`
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).
