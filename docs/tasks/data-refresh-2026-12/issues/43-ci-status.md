# 43 — CI status from the CLI

Type: task
Status: claimed
Claimed-by: mth-remote-session (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

No session could read Forgejo CI results on 2026-12-09 (the API returned nothing without a token), so whether the push-guard CI step from ticket 33 (git-filter-repo download, `CI` set) works is still unknown.

Add `just ci-status [branch]` using the existing `tea` login: latest workflow runs for the branch with job results and a pointer to the log. Then check the ticket 33 and 38 CI steps on `main` and record the result here.

## Done when

- `just ci-status main` shows the latest run
- The push-guard and claim-test CI steps are confirmed green, or a follow-up is filed
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).
