# 82 — Check tracked files for conflict markers and the site HTML for syntax errors

Type: task
Status: done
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

## Comments

**2026-12-11:** Two checks added, both run first in `just check-fast` and `just check` and as CI steps, with tests on synthetic files (`just check-markers-test`, `just check-html-test`).
- `just check-markers` (`scripts/check_markers.py`) reads every file `git ls-files` lists and fails on a line starting with exactly seven `<`, `|` (the diff3 base marker) or `>` followed by a space or the end of the line. A line of exactly seven `=` fails only when the same file also has one of those markers, so markdown setext underlines pass and a half-resolved conflict, which always leaves an outer marker, is still caught. Symlinks, files deleted in the working tree and binary files are skipped. It reports `path:line` only, never the line text. Tests build their markers at run time, so no exemption list is needed.
- `just check-html` (`scripts/check_html.py`) parses `site/*.html` with `html.parser` and tracks only elements whose end tag is required (div, script, style, section, main, nav, header, footer, aside, article, form, button, select, textarea, ul, ol, template, svg). It fails on an unclosed element, a close that does not match the innermost open element, or a stray close. Inline JSON-LD must parse as JSON. Inline JavaScript goes through `node --check`; without node that step is skipped with a note.
- Checked by hand: a marker appended to `site/index.html` and a broken inline `<script>` each fail `just check-fast`, as does a marker appended to the justfile.
- An unclosed `<script>` followed by a later script swallows the markup up to the next `</script>`. `node --check` then reports a syntax error at the unclosed tag; without node, that case goes undetected.
