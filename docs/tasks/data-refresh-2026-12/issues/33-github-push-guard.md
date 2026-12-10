# 33 — GitHub push guard

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

On 2026-12-09 at 08:47 the branch `chore/cue-v0.18.0` was pushed to `origin` (the public GitHub mirror) with unscrubbed Forgejo history, including `a private file`. The local branch had `origin` as its upstream, so a plain `git push` sent it to GitHub. The pre-push hook did not exist yet (added at 11:39, `b36d274`). An older branch from February, `claude/setup-project-todos-WSIZT`, also carried pre-scrub history. Both branches were deleted from GitHub the same day, and local `main` now tracks `forgejo/main`. Copies that were already fetched or cached may survive.

The current hook (`scripts/hooks/pre-push`) still leaves two gaps:

1. **It trusts history already on the remote.** It checks only commits outside `--remotes=<remote>`. If unscrubbed history reaches GitHub once, every later push built on it passes.
2. **It checks less than `just publish-github` does.** It matches only `docs/*outreach-draft*.md`. It does not check commit identities against the publish mailmap, or the replace-text/replace-message rules (private paths, session links).

Change the hook so that, for any GitHub remote:

- Only `refs/heads/main` may be pushed; any other ref is refused (deletions stay allowed).
- The pushed commit must not be reachable from any `refs/remotes/forgejo/*` ref, because a `publish-github` rewrite never is. This refuses raw Forgejo history outright.
- The full history being pushed is verified with the same checks `publish-github` runs (draft paths, identities against `$rules/mailmap`, every replace rule). It is not limited to commits the remote lacks. Factor the checks into one script that both `publish-github` and the hook call, so they cannot drift. Report counts only, never the private strings.
- If the rules directory is missing, refuse rather than skip.

Also add a check (in `just check` or the hook installer) that warns when any local branch's upstream is on `origin`.



## Done when

- A test (shell or `unittest`) shows the hook refusing: a non-main ref; a commit reachable from `forgejo/main`; a history with an outreach draft; an unmapped identity; a replace-rule match; a missing rules directory. It also shows the hook allowing a clean `publish-github` copy and a branch deletion.
- `publish-github` and the hook share one verification script.
- `just check` passes
