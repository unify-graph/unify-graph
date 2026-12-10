# 86 — Publishing refuses to rewrite published history without explicit approval

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

A publish whose rewritten history does not fast-forward the published `main` replaces public history. That should only happen with the maintainer's explicit approval, but today the tooling prints a `push --force` line either way.

- `just publish-github`: after building and verifying the copy, fetch the published `main` and compare. If the copy fast-forwards it, print a lease-based push line (`--force-with-lease=main:<published sha>` or a plain push). If not, print `REWRITES PUBLISHED HISTORY: needs maintainer OK`, list the count of published commits that would become unreachable, and exit non-zero.
- Pre-push hook (GitHub remote): refuse a non-fast-forward push to `main` unless `UNIFY_ALLOW_REWRITE=1` is set in the environment, so a pasted command cannot rewrite history by accident.
- Document the approval step in the agent docs for publishing.

## Done when

- `publish-github` exits non-zero with the warning when the copy does not fast-forward, and prints a lease-based push line when it does
- The pre-push hook refuses a non-fast-forward push to `main` without `UNIFY_ALLOW_REWRITE=1`
- Tests on throwaway repos cover both paths; `just check` passes

## Comments

**2026-12-10.** Done as above. The comparison lives in `scripts/publish_ff_check.sh`, which `publish-github` runs last; for a first publish (no `main` on GitHub yet) it prints a lease that requires `main` to be absent. The hook treats a published commit missing from the local repository as not fast-forward. `UNIFY_ALLOW_REWRITE=1` skips only the rewrite check. `just hooks-test` covers the check script (first publish, fast-forward, rewrite, unreadable remote) and the hook (fast-forward allowed, rewrite refused, rewrite allowed with the variable, publish checks still applied with it). Approval step documented in `docs/agents/github-publish.md`.
