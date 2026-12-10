# 65 — README and source-doc follow-ups

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Left over from ticket 63's accuracy pass (each item verified there):

- The README intro cites external figures nobody here can check ("15+ projects", a search engine's document count, another project's node count). Rephrase without numbers or cite a dated source.
- ProPublica 990 enrichment is published but not registered: add it to `.kb/sources.cue` and `docs/sources/README.md` with role and licence, or stop publishing it.
- `docs/sources/README.md` still says two sources await a ticket-26 decision; ADR-010 decided both.
- `.kb/sources.cue` descriptions quote counts from the 135-entity graph; drop the counts or make them checked.
- ADR-011 lists CourtListener filings and grand jury transcripts as corroborating documents, but `candidate_sweep.py` uses only the House Oversight and Senate Finance texts: amend the ADR or the script.
- `site/data/graph.gexf` builds as 0 bytes: find the cause (a type error on `reciprocity_pct` was seen in an earlier build) and fix, or drop the export.
- `site/CNAME` and `deploy.sh` belong to an old deployment; remove them if the Pages workflow doesn't need them.
- `.github/workflows/pages.yml` is manual-only (`workflow_dispatch`) with a comment saying the repo is private and Pages is gone; both are stale. Deploy on push to `main` again (so `just publish-github` deploys the site), and fix the comment.
- The attribution lists are written four times (README, site about panel, comparison footer, `docs/sources/README.md`): generate or check them from `.kb/sources.cue`.

## Done when

- Each item fixed or closed with a reason in Comments
- `just check` passes

## Comments

2026-12-10, per item:

- **README intro figures.** Fixed: the intro, the depth/breadth paragraph and "Different tool, different job" no longer quote other projects' counts ("15+", a document count, a node count). The comparison table cells and `site/compare.html`'s per-project figures were left as they are: they are a separate, sourced comparison, outside this bullet; whether to date or drop them is left to the maintainer.
- **ProPublica.** Closed: already decided and done before this ticket was worked. It is registered as SRC-024 (`.kb/sources.cue`, now `published: false`), described in `docs/sources/README.md` and `LICENSE-DATA`, kept out of `site/data` by `build.sh`, and guarded by `scripts/check_site_data.py`. Ticket 67 covers turning it into a lead and adding the 990 filings.
- **docs/sources/README.md ticket-26 lines.** Fixed from ADR-010: SRC-007 is published facts-only and attributed; SRC-022's hashes and scan dates are published with attribution. Also dropped a stale note that the research note lived on another branch.
- **.kb/sources.cue counts.** Fixed: the "N of 135 entities" figures (SRC-002/003/004/007/008/009/010) and SRC-011's docket, filing and party-entity counts are dropped. Dated facts about the sources themselves (row counts, record_count) stay.
- **ADR-011 vs candidate_sweep.py.** Fixed by ADR-014 (`.kb/decisions.cue`), which records that document-text corroboration reads only House Oversight and Senate Finance text; ADR-011's consequences point to it. The sweep is unchanged.
- **graph.gexf 0 bytes.** Already fixed by ticket 68 (`_uniform_numbers` in `scripts/analyze.py` promotes `reciprocity_pct` to float, and a failed export now fails the build); a local build writes about 224 KB. Added the check: `scripts/check_site_data.py` fails on any empty file in `site/data`. `graph.gexf` is now listed in the README's data pipeline table.
- **site/CNAME and deploy.sh.** Removed: the Pages workflow deploys `site/` through `actions/deploy-pages` and never read either. The workflow's Surge step went with them. `.gitlab-ci.yml` still has a manual Surge job with the domain passed on the command line, so it does not need `site/CNAME`; left as is.
- **pages.yml.** Deploys on push to `main` and on `workflow_dispatch`, with a current comment. It now runs `build.sh` instead of a copy of its steps, so the deploy also ships the FtM, GEXF and GraphML exports, and `check_site_data.py` and the `site/data` privacy scan run before the upload, so a failure stops the deploy. The deploy job is unchanged. Its inputs are tracked files only (root `.cue`, `scripts/wikidata_enriched.json`, `scripts/wikidata_qids.json`); no cache or local names file is read.
- **Attribution lists.** Checked: `just check-sources` (`scripts/check_sources.py`) now fails when an attribution list misses the credit of a published source that sets `attribution` in `.kb/sources.cue`. Lists checked: the README source table, the site's about panel, the comparison page footer, `docs/sources/README.md` (new Attribution section), `docs/PUBLICATION.md` and `LICENSE-DATA`. `#Source` gains `published` (default true; SRC-024 sets false). SRC-007 and SRC-011 gained `attribution` lines, since both are credited. The comparison footer gained the four credits it lacked (epsteininvestigation.org, CourtListener, doj-rescan, kabasshouse).
