# Unify Graph - CUE Investigation Model

`*.cue` at the root is the authoritative data model; `site/` is the static D3 site built from it.

## Context budget

Never read these whole: `discovery.json`, `discovery2.json` (raw discovery data, up to 1.1 MB), `graph.json`, `report.json`, `insights.json`, `analysis_export.json`, `scripts/*_results.json`. `site/data/*.json` is regenerated build output, some of it large. Look up candidates only with `just candidate <key or hash prefix>`: `.kb/candidates.cue` and `.kb/candidates.local.cue` hold candidate names, some withheld, and a grep or full read puts them in context. Inspect structure with `head -c 500`, or query the CUE directly with `mise exec -- cue export -e <expr> ./...`.

## Checks

Run `just setup` once in every new worktree (names-file link, shared cache link, shared `.venv`); without it `privacy-check` fails. Land work on main with `just land`, which runs `just check` on the merged tree; run `just check` before every other push (vet, `.kb` vet, build, published-figure check). The pre-commit hook runs `just check-fast`. After changing entities or connections, run `python3 -I scripts/check_counts.py --fix` so the site and README figures match the data.

## Analysis and site rules

From the December 2026 sweep (`docs/tasks/frontend-analysis-sweep-2026-12/`). The graph is collected outward from one entity (the hub), about named and mostly living people, so:

- **Links are undirected.** Which entity's file a link is written in is bookkeeping. Compute on `_adjacency` in CUE and the undirected graph in `scripts/analyze.py`; never on declared direction. One-way links stay a data-entry gap.
- **No composite scores and no inferred types.** Do not add weighted scores, or anything that reads a network type, role or pattern (broker, bottleneck, crime pattern) off the graph's shape.
- **Rank with the hub removed, and publish the range.** Any ranking of entities uses the hub-removed graph and carries its resampled rank range.
- **Page text states what a measure is**, not what it implies about a person. No "at risk", "exposed", "discredit", "controls". A gap is a task for the data, not a finding about an entity.
- **Flows:** when `destination` is a stand-in (a class, a fund, a regulator), set `paid_to`; views and exports show that recipient.
- **Entity pages** (`scripts/entity_pages.py`) are `noindex`, stay out of the sitemap, and omit notes, dates of birth and nationalities.
- **The site loads nothing from another host.** Libraries live in `site/vendor/`; `site-smoke` fails on an outside request. The DugganUSA search runs only on a button press.
- **Site layout:** `site/index.html` is markup; styles are in `site/css/site.css`, script in `site/js/*.js` (classic scripts sharing one global scope, loaded in order; no build step). A new view needs a nav button, an entry in `VIEWS` (`js/core.js`), a branch in `switchView` (`js/app.js`) and a script tag.
- After changing analysis or the site, run `just check-parity`, `just analyze-test`, `just entity-pages-test` and `just site-smoke` (all in `just check`).

## Remotes

`forgejo` is the primary remote and where branches go. `origin` is the public GitHub mirror that deploys Pages: push there only when asked, and publish main with `just publish-github`. Before any visibility change, run `just publish-preflight`; see `docs/agents/github-publish.md`. Forgejo history still holds private outreach drafts, which the pre-push hook refuses to send to GitHub. Correspondence drafts live outside the repo.

## Sources

External sources are registered in `.kb/sources.cue` (typed; `just kb-vet`) and described for people in `docs/sources/README.md`. A new source goes in both. Licence and publication rules are ADR-009 in `.kb/decisions.cue`.

## Agent skills

### Issue tracker

**Before proposing or starting work**, check `docs/tasks/*/issues/` for an existing ticket and its `Status:` line on `forgejo/main` (run `git fetch forgejo` first; `just claims` lists tickets in progress, from the `forgejo/claims` branch). Then run `just start NN [slug]` before any work (`just start-new SLUG "Title"` for a new ticket): it claims the ticket and makes a locked worktree; if it refuses, someone else has it. Tickets are local markdown, one directory per feature and one file per ticket. See `docs/agents/issue-tracker.md`.

### Local names file

`.kb/candidates.local.cue` is a link to one canonical copy outside the repo, made by `just setup`. See `docs/agents/local-names-file.md`.

### Shared caches

Sweep caches live in one shared root (`$UNIFY_CACHE_DIR`, default `~/.cache/unify-graph`); `.cache` is a link to it. `just cache-status` shows what is cached. See `docs/agents/shared-cache.md`.

### Triage labels

Default five roles (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`), recorded as a `Status:` line. See `docs/agents/triage-labels.md`.

### Domain docs

`GLOSSARY.md` at the repo root. Decisions (ADRs) are entries in `.kb/decisions.cue`. See `docs/agents/domain.md`.
