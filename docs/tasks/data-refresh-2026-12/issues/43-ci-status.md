# 43 — CI status from the CLI

Type: task
Status: done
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

**2026-12-10:** `scripts/ci_status.py` + `just ci-status [branch]`; `--sha <sha>` exits 0 success / 1 failure or cancelled / 2 still running / 3 no run, so `until ...; [ $? -ne 2 ]` waits on a commit. Token comes from the `tea` login matching the forgejo remote and is never printed. This Forgejo (14.0.2) serves no job logs through the API (404), so failed runs print their web URL instead.

Findings on first use: CI on `main` had been red since ticket 38 (runs 100-114). Cause: the claim tests ran `claim_ticket.py` (which uses `git commit-tree`) without a git identity, and the runner has none. Fixed in 80d1dbd (test passes an identity). Run #120 on 80d1dbd is green, which also confirms the ticket 33 push-guard step (git-filter-repo download, `CI` set) and the ticket 38 claim-test step work on the runner.
