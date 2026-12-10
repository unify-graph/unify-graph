# 83 — Retro follow-ups from ticket 67

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Environment fixes from ticket 67's retrospective.

1. **One session per worktree.** `just start NN [slug]` refuses when `.claude/worktrees/tNN` exists or another worktree is locked for the ticket, then claims it, creates the worktree on `ticket/NN-<slug>` from `forgejo/main`, locks it (`ticket NN (<CLAIM_AS>)`) and runs `just setup`. CLAUDE.md and `docs/agents/issue-tracker.md` point to it.
2. **Stable candidate dates.** `candidate_sweep.py` keeps `last_seen` on a record whose other fields did not change, so a sweep on a new day touches only changed records. `last_seen` is now the date of the last sweep that saw the record and changed it.
3. **One never-published list.** Sources set `never_publish` paths in `.kb/sources.cue` (SRC-024: `propublica_enriched.json` in `scripts/` and `site/data/`). `scripts/never_published.txt` is generated from it (`check_sources.py --fix`, checked by `just check-sources`) and read by the `publish-github` rewrite, `publish_verify.sh` (and so the GitHub pre-push hook) and `check_site_data.py`.
4. **Candidate names stay out of context.** CLAUDE.md points candidate lookups to `just candidate`.
5. **Browser smoke test.** `just site-smoke` serves the built site, selects one entity of each type and fails on any page or console error. The shared venv installs Playwright; Chromium also needs the system's `libnss3`. Not in `just check` until every machine that runs it has a browser.
6. **Matcher parity.** A test keeps `irs990_sweep.py`'s officer matching and candidate dedup in agreement, so a 990 name is either connected or a candidate.
7. **Ticket comment wording.** `docs/agents/public-wording.md`: comments state results and decisions, not how the run went.
8. **Counts before commit.** `check-fast` (pre-commit) gains `counts-staged`: when a root `.cue` is staged it builds and runs `check_counts.py`.

## Done when

- Each item above is in place with a test where one applies
- `just check` passes
