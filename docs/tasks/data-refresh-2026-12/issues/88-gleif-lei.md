# 88 — GLEIF LEI and corporate structure for organisations

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

GLEIF publishes Legal Entity Identifiers and parent/child relationships for companies (CC0, bulk files and a free API). Identifier matches already proved more reliable than name matches (OpenSanctions, SEC).

- Register GLEIF as a new source in `.kb/sources.cue` (ID overlay plus evidence for relationships; licence CC0; attribution GLEIF) with script and overlays (ticket 49 rules).
- A sweep (`scripts/gleif_sweep.py`, shared cache) that finds the LEI for organisation entities, preferring identifier routes (Wikidata P1278, SEC CIK) over names; name-only matches go to a review list.
- Write `external_ids.lei`, and record direct and ultimate parent relationships only where both ends are already entities (connection_details with the GLEIF relationship record as a registered document).
- Publish identifiers and relationship facts only.

## Done when

- Source registered; LEIs written for matched organisations, name-only matches on a review list
- Parent links only between existing entities, each with a cited document
- `just check` passes
