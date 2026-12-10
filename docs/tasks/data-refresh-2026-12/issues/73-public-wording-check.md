# 73 — Publish check for private wording in published docs

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Add a publish-time check against a private wordlist kept with the publish rules (outside the repository), so tracked docs can't carry terms that must stay off the public mirror; plus a short wording note in `docs/agents/`.

- The check runs over the tree being published (in `publish_verify.sh` or the privacy scan) and reports file:line only, never the matched term.
- The wordlist itself never enters the repository; only the code path that reads it does.
- The wording note: tracked docs describe what the tooling does; correspondence and other text for outside readers lives in the private drafts folder.

## Done when

- Publishing refuses when a tracked file contains a term from the private wordlist (reporting file:line, never the term)
- The wording note is linked from the agent docs
- `just check` passes

## Comments

**2026-12-10:** Done.
- Interface: `private-terms.txt` in the publish rules dir (`UNIFY_PUBLISH_RULES`), UTF-8, one term per line; blank lines and lines starting with `#` ignored; plain lines are case-insensitive substring matches; lines starting with `re:` are Python regular expressions, matched case-insensitively. If the file is missing, `publish_verify.sh` prints a note and skips this check (no failure), so existing setups keep working.
- `scripts/private_terms.py`, run by `scripts/publish_verify.sh` with `python3 -I`, so it runs only where that script runs: on the scrubbed copy `just publish-github` builds, and in the GitHub pre-push hook. It is not part of `just check` (the unscrubbed tree may hold strings the rewrite replaces). It scans every file in the tree of the verified rev, tip tree only: history is covered by the replace rules and the privacy scan. It prints `file:line` per hit and a count, never the term or the line; a path that itself matches is shown as `tree entry N`. Any hit or an invalid `re:` rule refuses the publish.
- Tests, synthetic terms in a temp rules dir only: `just private-terms-test` (unit; in `just check`) and three cases in `just hooks-test` through the pre-push hook (hit refused with `file:line` only, term removed before the tip allowed, missing wordlist skipped with a note).
- Wording note: `docs/agents/public-wording.md`, linked from `issue-tracker.md` and `github-publish.md`.
