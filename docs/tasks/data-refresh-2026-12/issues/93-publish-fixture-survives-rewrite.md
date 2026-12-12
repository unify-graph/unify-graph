# 93 — Pre-push test fixture survives the publish rewrite

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

On the GitHub mirror, `just hooks-test` fails: `test_refuses_history_with_outreach_draft` in `scripts/test_pre_push.py` expects the pre-push hook to refuse a history that touched `docs/*outreach*`, but the hook allows the push. The publish rewrite replaced the test's fixture path with text that no longer matches that glob, so the history it builds contains nothing the hook should refuse. Every clone of the mirror, cloud sessions included, fails `just check` because of this. The same path is used in three places in the test file.

- Use one module-level fixture constant: a neutral path that clearly isn't a draft (e.g. `docs/test-outreach-fixture.md`) and that still matches `docs/*outreach*`.
- Check it against `replace-text.txt` in the publish rules dir without printing the rules. If a rule matches any path under the glob, narrow that rule instead of working around it in the test. Record in a comment here that a rule changed, not what it says.

## Done when

- `just hooks-test` passes on Forgejo `main`
- `just publish-github` builds a copy in which `cd scripts && python3 -m unittest test_pre_push` passes
- `just check` passes

## Comments

**2026-12-11:** The three fixture paths in `scripts/test_pre_push.py` are now one module-level constant, `OUTREACH_FIXTURE = "docs/test-outreach-fixture.md"`, which still matches `docs/*outreach*`. Checked against the publish rules without printing them: one replace-text rule matched the old fixture paths, and none matches the new one or any other test path under the glob. That rule only covers draft-shaped names, so it was left unchanged. `just hooks-test` and `just check` pass.

A `just publish-github` copy of this branch was built (not pushed): `cd scripts && python3 -m unittest test_pre_push` passes in it, 34 tests. That run stopped at `publish-verify` on an unrelated commit identity already on `main`, which needs a mapping in the publish rules before the next publish.
