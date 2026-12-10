# Task: Publish Dataset on CKAN

Status: ready-for-human

## Goal
Publish unify-graph dataset on CKAN (Comprehensive Knowledge Archive Network) or similar open data platform to increase discoverability and enable federated data pipelines.

## Approach
1. Prepare dataset exports: graph.json, graph.toon, external_ids.json, analysis_export.json, FtM JSONL
2. Create CKAN dataset record with metadata: title, description, tags (Epstein, network-analysis, open-data), frequency (monthly), license (CC-BY-4.0 or similar)
3. Upload files to CKAN or link via GitHub Releases
4. Add dataset DOI (via Zenodo or DataCite if CKAN doesn't provide)
5. Update project README with CKAN/Zenodo citation info and badge
6. Add CKAN harvest metadata to project site (enable automatic indexing)
7. Monitor CKAN for citations and downstream usage

## Files to Create/Modify
- `docs/PUBLICATION.md` (new) — CKAN dataset metadata and access instructions
- `README.md` — add CKAN/DOI badge and citation section
- `.github/workflows/ckan-publish.yml` (new) — auto-publish on release (optional)
- Project LICENSE file — ensure CC-BY-4.0 or equivalent chosen

## Dependencies
- CKAN instance selected (data.world, European Data Portal, national open data portals, etc.)
- Dataset exports finalized (already building)
- License chosen (recommend CC-BY-4.0)

## Effort
S (1-2 days: metadata creation, upload, documentation, citation setup)

## Update (2026-12-10, later)

Checklist items 8 and 9 in `docs/PUBLICATION.md` are done: `wikidata_enriched.json` is allowlist-only (ticket 72) and a name-free audit found no family members; `LICENSE` (MIT, code) and `LICENSE-DATA` (CC BY 4.0) exist. A first data release is tagged (`data-2026.12.10`). Recommended: close 013 (CKAN dropped) and track the Zenodo deposit separately, after a quiet period with no schema or promotion churn, since a DOI is permanent.

## Prep note (2026-12-10)

Agent prep is done: [`docs/PUBLICATION.md`](../PUBLICATION.md) (metadata, licence
and attribution, resource list, Dataset markup check, release bundle, Zenodo
plan, checklist) and [`CITATION.cff`](../../CITATION.cff). Nothing was submitted.

Maintainer decision (2026-12-10): CKAN is dropped as the target (only if an
institution offers to host a catalogue entry). Zenodo is planned, not done.

Remaining human steps, in order:

1. Resolve the checklist blockers in `docs/PUBLICATION.md`: register ProPublica
   (or drop `propublica_enriched.json`), review `wikidata_enriched.json`, decide
   and add a `LICENSE`.
2. Google Dataset Search: nothing to submit. Optionally fill the Dataset markup
   gaps listed in `docs/PUBLICATION.md` in a site change.
3. Build and review the first release bundle, then create the GitHub Release on
   a tag published through `just publish-github`.
4. Later: archive a reviewed release on Zenodo and reserve the DOI only then
   (permanent). Add the DOI to `CITATION.cff`, README and site markup.
