# 65 — README and source-doc follow-ups

Type: task
Status: ready-for-agent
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
