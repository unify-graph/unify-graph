# 77 — FEC campaign contributions as a source

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Federal Election Commission contribution records (public domain, free API) give dated, documentary links between people in the graph and political committees or candidates.

- Register the source in `.kb/sources.cue` (role evidence plus ID overlay, licence public domain, attribution FEC) with its script and overlays (ticket 49 rules).
- A sweep (`scripts/fec_sweep.py`, cached in the shared cache, API key from an env file outside the repository if required, never printed) that matches contributors by name plus employer/occupation/city, conservatively: exact name with a corroborating field; ambiguous matches go to a review list, not the graph.
- Register matched filings as `#Document`s (doc_type `financial_record`) and cite them on the person; add committee and candidate links only where the recipient is already an entity.
- Respect the enrichment allowlist pattern (ticket 72): publish only reviewed fields (date, amount, recipient, filing ID), never home addresses.

## Done when

- Source registered; sweep cached and repeatable
- Matches reviewed before they enter the graph; addresses never published
- `just check` passes (incl. privacy and site-data checks)
