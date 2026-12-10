# 72 — Enrichment scripts fetch only reviewed properties

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Enrichment scripts decide for themselves which properties to fetch from external sources, so a new or changed query can bring personal or restricted data into the published files without review.

- Each enrichment script (`wikidata_enrich.py`, `propublica_enrich.py`, and any other that writes into published data) fetches only an explicit, reviewed allowlist of properties, kept in one place with a one-line reason per property.
- Extend `scripts/check_site_data.py` so the published enrichment files may only contain allowlisted keys; anything else fails `just check`.
- Adding a property means editing the allowlist (a reviewable diff).

## Done when

- Every enrichment script reads its allowlist; a non-allowlisted key in published data fails `just check`
- A test covers an unexpected key
- `just check` passes
