# 96 — Claude Code guards, add-source skill and evidence-reviewer agent

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Turn the context-budget rules in `CLAUDE.md` into checks Claude Code runs itself, and package two workflows that agents repeat.

- Pin `CUE_VERSION` in the GitHub Pages and Forgejo CI workflows to the version mise installs locally (v0.18.0), instead of the latest release.
- A PreToolUse hook that refuses reads of `.kb/candidates*.cue` and of the large data files (`discovery*.json`, `graph.json`, `report.json`, `insights.json`, `analysis_export.json`, `scripts/*_results.json`), pointing to `just candidate` and `head -c 500`.
- A PostToolUse hook that runs `cue vet` after an edit to a `.cue` file and shows the errors.
- An `add-source` skill: the checklist of files a new source touches.
- An `evidence-reviewer` subagent: drafts connection-evidence suggestions for the maintainer from cached text, outside the repo, without recording decisions.

## Done when

- The hooks are in `.claude/settings.json` and covered by `just claude-hooks-test` (in `just check`, `check-published` and Forgejo CI)
- The skill and agent are tracked under `.claude/`
- `just check` passes

## Comments

**2026-12-12:** Done.

- **Read guard** (`.claude/hooks/guard_reads.py`, on Read, Grep and Bash). It refuses Read of the guarded files, Grep whose path or glob targets them or that searches `.kb/` without a glob, and shell commands that dump or search them. `just candidate`, `head -c N`/`--bytes` and commands that only name the files (such as `git add` or `cue vet`) are allowed. A malformed payload passes, so the hook never blocks Claude by mistake. Limitation: a Grep across the whole repository with no path or glob can still return lines from the guarded files; `AGENTS.md` still covers that case.
- **cue vet hook** (`.claude/hooks/cue_vet.sh`, after Edit, Write and MultiEdit). It vets the root package (`cue vet ./...`) or `.kb` (`cue vet -c=false .`), depending on where the edited file is, and returns the first 40 lines of errors. Each run takes about 1 to 2 seconds.
- **Skill** `.claude/skills/add-source/SKILL.md` and **agent** `.claude/agents/evidence-reviewer.md`, written from the patterns of tickets 76, 77, 84, 88 and 89. `.gitignore` now tracks `.claude/hooks/`, `.claude/skills/` and `.claude/agents/`; worktrees and local settings under `.claude/` stay ignored.
- `CUE_VERSION` is pinned to v0.18.0 in both workflows.
