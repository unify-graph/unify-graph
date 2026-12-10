# 45 — NetworkX figures in check

Type: task
Status: done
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

**2026-12-09:** done. `check_counts.py` now reads `site/data/networkx.json` when `.venv` exists and checks five metrics: `nx_communities`, `nx_mismatch`, `nx_c0_size`, `nx_c0_clusters` and `nx_c0_top`. It also checks `data-count="communities"` and the `/148` denominator. A missing `networkx.json` fails the check, and so does one whose node set or undirected edge count differs from the CUE graph ("run `just build`"). `just check` builds first, so it always runs `analyze.py`. Without `.venv`, these figures are still warnings.
- **Mismatch rule:** the same as the `index.html` legend. It counts the entities whose cluster isn't the plurality cluster of their community, and ties go to the cluster seen first in node order.
- **Determinism:** `analyze.py` uses greedy modularity, not Louvain. It has no random state, so no seed was needed (noted in `detect_communities`). Two builds produced a byte-identical `networkx.json`, apart from `generated`.
- **Stale figures fixed with `--fix` (compare.html):** 93/148 is now 90/148 (2 places), 49 entities is now 48, and "no more than 9" is now 8. 12 communities and 14 clusters were already correct.
- **Results:** `check-counts` went from 0 mismatches and 5 warnings to 0 mismatches and 0 warnings. A hand-set "13 communities" fails with exit 1, and a tampered `networkx.json` fails as stale.
- **Open:** `requirements.txt` doesn't pin networkx. A different networkx version could change the communities and fail `check`; neither CI job runs `check_counts`.
