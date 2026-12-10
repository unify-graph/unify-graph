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

## Comments

**2026-12-09, implementation on branch `ticket/33-github-push-guard-impl` (not merged).**

- `scripts/publish_verify.sh <rev>` is the one verifier. `publish-github` and `scripts/hooks/pre-push` both call it. It checks everything reachable from `<rev>`:
  - outreach draft paths;
  - author and committer emails against the canonical `$rules/mailmap` emails (comments are ignored);
  - every replace-text and replace-message rule, matched as git-filter-repo matches them (`literal:`, `glob:`, `regex:` as Python `re`, over the whole text). An invalid pattern fails the check.

  It reports counts only. A missing rules file fails the check.
- On GitHub remotes the hook:
  - allows deletions;
  - refuses any destination other than `refs/heads/main`;
  - refuses history that shares any commit with `refs/remotes/forgejo/*`. This is stricter than "reachable": it also refuses history built on top of raw Forgejo commits. When no forgejo refs exist, as in the `publish-github` copy, it prints a note and relies on the verifier;
  - runs the verifier over the full pushed history.

  Other remotes are not checked.
- `publish-github` keeps its filter-repo flags and its printed push command. It now sets `core.hooksPath` in the cleaned copy, so the manual push also goes through the hook.
- `scripts/check_upstreams.sh` warns when a branch's upstream is on `origin`. It runs from `just install-hooks` and `just check`, and in CI.
- `scripts/test_pre_push.py` (`just hooks-test`, part of `just check` and CI) runs 20 tests. They use throwaway repos and fake rules only. CI installs git-filter-repo, so the real-rewrite test does not skip there.
- Not done:
  - Author and committer names are not checked against the mailmap, only emails. Name leaks are caught only by replace rules.
  - GitHub remotes are still detected by `github` appearing in the URL.
  - Rules are matched against a `git log -p` dump. An anchored rule (`^...`) cannot match blob content, because those lines carry a `+` or `-` prefix. The old check had the same gap.
  - The real rules have not been run against the new matcher (Python `re` instead of `grep -E`). Run `just publish-github` once before merging to confirm the real history still passes. It only builds the copy and prints the push command.
