# 94 — Publishing runs the checks on the cleaned copy

Type: task
Status: ready-for-agent
Blocked by: 93

Spec: [spec.md](../spec.md)

## What

`scripts/publish_verify.sh` proves that the cleaned copy holds nothing private. Nothing proves the cleaned copy still works. The replace-text rules rewrite blob content everywhere, code and test fixtures included, and a rule that matches code breaks the published tree without anyone noticing. This has already happened once: a rewritten fixture path in `scripts/test_pre_push.py` made `just hooks-test` fail on the mirror (ticket 93).

- Add a recipe (e.g. `just check-published`) that runs every check that passes in a fresh clone with no `forgejo` remote, no names file, no shared cache and no publish rules dir: at least `vet`, `kb-vet`, `build`, `check-counts`, `check-parity` and every `*-test` recipe. List each check left out, with the reason, in the recipe's comment. `site-smoke` belongs in it if Playwright's Chromium is available, and should be skipped with a note if not.
- In `publish-github`, run it in the cleaned copy after `publish_verify.sh` and before `publish_ff_check.sh`. Set up the copy so it looks like a public clone: shared venv yes, names file no (point `UNIFY_STATE_DIR` at an empty directory for that run). On failure, exit non-zero, name the failing recipe, print no push line, and leave the copy in place as it does now.
- Add the same recipe as a step in `.github/workflows/pages.yml` before the build, so a broken mirror also shows up in GitHub Actions.

## Done when

- With ticket 93's change reverted, `just publish-github` fails and names `hooks-test`, and prints no push line
- With it in place, `just publish-github` passes and prints the push line as before
- A test on a throwaway repo covers a rule that rewrites a test fixture and makes the check fail
- `just check` passes

## Comments

