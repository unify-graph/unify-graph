# Unify Graph Agent Instructions

`*.cue` at the root is the authoritative data model. `site/` is the static D3 site built from it.

## Context and privacy

- Never read raw files wholesale: `discovery.json`, `discovery2.json`, `graph.json`, `report.json`, `insights.json`, `analysis_export.json`, `scripts/*_results.json`, or large `site/data/*.json`.
- Use `just candidate <key or hash prefix>` for candidate names. Withheld names remain in `.kb/candidates.local.cue`, linked from outside the repo by `just setup`.
- Use CUE exports for focused queries; do not search candidate names in repository text.
- Correspondence drafts stay outside the repository.
- In Claude Code, `.claude/settings.json` enforces the first two rules with a read guard (`.claude/hooks/guard_reads.py`) and vets CUE after each `.cue` edit (`.claude/hooks/cue_vet.sh`); tests: `just claude-hooks-test`.

## Setup and verification

- Run `just setup` once in every worktree.
- Run `just check` before pushing. It includes CUE and knowledge-base vet, build, generated counts, parity, analysis, entity pages, site smoke, privacy, and source checks.
- Run `python3 -I scripts/check_counts.py --fix` after changing entities or connections.
- Run `just check-parity`, `just analyze-test`, `just entity-pages-test`, and `just site-smoke` after changing analysis or the site.
- Land work with `just land`, which merges the branch and runs `just check` on the result.

## Tickets and worktrees

- Before proposing or starting work, fetch Forgejo and check `docs/tasks/*/issues/` plus `just claims`.
- File a new ticket with `just start-new SLUG "Title"` or an existing ticket with `just start NN [slug]`.
- Work only in the ticket worktree and branch created by `just start`/`just start-new`.
- Commit tickets and implementation branches as a normal feature; push branch work to Forgejo, not the public mirror unless explicitly requested.
- Ticket conventions, numbering, statuses, comments, claims, and land instructions are in `docs/agents/issue-tracker.md`.

## Domain and source rules

- Read `GLOSSARY.md` before domain work. Its vocabulary governs names in tickets, code, tests, and proposals.
- Decisions are CUE entries in `.kb/decisions.cue`; `docs/adr/` is not used in this repository.
- Sources are registered in `.kb/sources.cue` and described in `docs/sources/README.md`. A new source goes in both.
- Do not infer graph types or network roles from shape. Do not add composite scores.
- Graph links are undirected; declarations in one entity file are bookkeeping. Use `_adjacency` and undirected analysis.
- Rankings use the hub removed graph and publish the resampled rank range.
- Page text describes measures, not implications about people.
- Stand-in flow destinations require `paid_to`.
- Entity pages are `noindex`, omitted from the sitemap, and exclude notes, dates of birth, and nationalities.
- The site has no cross-host runtime dependencies. Vendored libraries belong in `site/vendor/`.

## Layout map

- Root `*.cue`: authoritative model and schema.
- `.kb/`: source registry, decisions, candidate state, and private candidate link.
- `scripts/`: sweeps, build/analysis, validators, tests, ticket and publication tooling.
- `site/`: static HTML, CSS, classic JS, vendored assets, and generated build output.
- `docs/tasks/<feature>/`: specs and implementation tickets.
- `docs/agents/`: operational runbooks.
- `docs/sources/`: source documentation.
- `.claude/`: Claude Code hooks, the `add-source` skill (checklist for registering a source) and the `evidence-reviewer` agent (drafts connection-evidence suggestions for the maintainer).

Detailed runbooks:

- `docs/agents/issue-tracker.md`
- `docs/agents/domain.md`
- `docs/agents/local-names-file.md`
- `docs/agents/shared-cache.md`
- `docs/agents/github-publish.md`
- `docs/agents/public-wording.md`
- `docs/agents/triage-labels.md`
