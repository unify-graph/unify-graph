# 82 — Check tracked files for conflict markers and the site HTML for syntax errors

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`just check` passes even when `site/index.html` still contains git conflict markers: nothing checks the site HTML or tracked text files for leftover markers.

- Add a check (e.g. `scripts/check_markers.py`, run in `just check-fast` and CI) that fails on lines starting with `<<<<<<< `, `=======` (alone on a line) or `>>>>>>> ` in any tracked text file, reporting file:line.
- Add an HTML syntax check for `site/*.html`: parse with Python's `html.parser` and fail on unclosed or mismatched elements that matter (script, style, div nesting), and run `node --check` on inline scripts when node is available (skip with a note otherwise).
- Tests on synthetic files.

## Done when

- A planted conflict marker or broken inline script fails `just check-fast`
- Tests cover both checks
- `just check` passes
