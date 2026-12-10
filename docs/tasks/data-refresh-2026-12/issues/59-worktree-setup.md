# 59 — Agent worktrees: names link, shared cache and venv on setup

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Fresh worktrees (every agent gets one) lack three things that only exist after manual setup:

- **The names-file link** (`just names-link`, ticket 40). Without it, `privacy-check` silently skips its withheld-name class. Ticket 58's agent pushed a branch that was never checked for withheld names until the coordinator re-ran the scan in a linked worktree.
- **The shared cache link** (`just cache-link`, ticket 42). Sweeps fall back to an empty per-worktree `.cache/`.
- **A Python venv.** `just opensanctions` and `build.sh` call `.venv/bin/python3`, which a worktree doesn't have. Agents reached into the main checkout's venv instead.

Fix:
- Add `just setup` (idempotent): `names-link`, `cache-link`, and a venv. Prefer one shared venv (e.g. under `~/.cache/unify-graph/venv`, built with `uv` and Python 3.12 like CI) linked as `.venv`, so worktrees don't each install dependencies.
- Make `privacy-check` and `privacy-staged` **fail** outside CI when the names file is missing, with a message pointing at `just setup`. CI keeps its current skip-with-a-note (it has no names file by design). Detect CI by the env var the Forgejo runner sets.
- Mention `just setup` in `docs/agents/issue-tracker.md` (the agent brief) and the claim flow.

## Done when

- `just setup` in a fresh worktree makes `just check` (including the withheld-name scan) and `just opensanctions --help` work
- `privacy-check` fails locally without the names file and still skips in CI
- `just check` passes

## Comments

**2026-12-10 (agent, mth-peaceful-walrus):** done.

- `just setup` runs `names-link`, `cache-link` and the new `venv-link`, and is idempotent. The venv is a single shared one at `~/.cache/unify-graph/venv`, built from `requirements.txt` plus `pypdf` (for `house_oversight_sweep.py`, which uses `.cache/venv`, the same directory). It is rebuilt only when those change, using mise's Python 3.12. CI uses `uv`, but `uv` isn't installed on this box; `python -m venv` with pip gives the same pinned packages. `.venv` links to the shared venv. A real `.venv` directory is left alone. The `.gitignore` entry is now `.venv`, since a trailing slash doesn't match a symlink.
- `privacy-check` and `privacy-staged` now fail outside CI when the names file is missing, with a message pointing at `just setup`. CI keeps the skip-with-note: the runner sets `CI=true`, and `check.yml` now sets it explicitly too.
- The repo `CLAUDE.md`, the agent brief and the `build.sh` hint now point at `just setup`.
- Tests: `test_privacy_scan` (fails locally, skips in CI) and `test_cache` (venv build, link, idempotence, rebuild on requirements change, a real `.venv` left alone).
- All existing worktrees were already moved onto the shared cache earlier today (retro, ticket 62 follow-up). Their names links and venvs are not touched here; `just setup` fixes each one when it is next used.
