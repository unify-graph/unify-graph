# 98 — Sweep handoff: mark the GitHub port done; CI tracks the latest CUE release

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

- `docs/tasks/frontend-analysis-sweep-2026-12/README.md` still says GitHub `main` is ahead of Forgejo `main` and lists "merge GitHub `main` into Forgejo `main`" and "run the full `just check`" as open. Ticket 91 did both. Record that in the README.
- Ticket 96 pinned `CUE_VERSION` to v0.18.0 in `.forgejo/workflows/check.yml` and `.github/workflows/pages.yml` to match the version mise installs locally. The maintainer's policy is to track the latest CUE release everywhere, locally (mise `cue = "latest"`) and in CI. Set both workflows back to `"latest"`, which the install steps already resolve to the current release tag. `.gitlab-ci.yml` already uses `"latest"`.

## Done when

- The sweep README's "What changed" paragraph and items 1 and 2 of "Still open" say the port and the check were done in ticket 91
- Both workflows set `CUE_VERSION: "latest"`
- `just check` passes

## Comments

**2026-12-11.** Done. The other open items in the sweep README are unchanged.
