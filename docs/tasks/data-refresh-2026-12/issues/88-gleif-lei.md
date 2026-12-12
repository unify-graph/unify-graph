# 88 — GLEIF LEI and corporate structure for organisations

Type: task
Status: done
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

## Comments

**2026-12-11:** Done.

- Source: SRC-027 GLEIF (`evidence`, `id_overlay`), CC0, attribution "Legal Entity Identifier data from GLEIF (https://www.gleif.org), CC0", added to all six attribution lists. Script `scripts/gleif_sweep.py` (`just gleif`, `--offline` uses only the shared cache `gleif/`, `--out-dir` is a dry run); overlays `gleif_ids.cue` and `gleif_documents.cue`; tests `just gleif-test`.
- Rules (in the script's docstring): an LEI is written only by an identifier route. (a) Wikidata P1278 on the entity's QID, when the GLEIF record's names carry the entity's or its EDGAR name and the SEC route does not pick another LEI; (b) several P1278 values, one of which the SEC route picks; (c) no P1278, and the entity's SEC CIK gives an EDGAR name and state or country of incorporation that match exactly one GLEIF record. Every name-only match, tie or disagreement goes to `docs/sources/gleif-review.tsv`; annulled and duplicate registrations are never used. Decisions go in `reconcile_review.gleif` (new section, field `lei`).
- Counts: 37 Organization entities checked; 17 LEIs written (15 by a single Wikidata P1278, 9 of them with the SEC route agreeing; 1 where the SEC route picks one of two Wikidata LEIs; 1 by the SEC route alone). 7 on the review list, 13 with no GLEIF match.
- Review list: 5 name-only matches (a law firm whose exact name matches one US record, and four shell or trust entities whose only same-name records are in other jurisdictions); 1 where Wikidata's LEI belongs to a differently named Swiss bank; 1 where Wikidata lists two LEIs and the EDGAR name matches two GLEIF records. The tracked list gives counts, jurisdictions and the reason only; candidate LEIs and names are printed by `just gleif --offline`, so a namesake company is not tied to the graph in a published file.
- Parent links: direct and ultimate parent records are read for every written LEI and used only when the parent's LEI is another entity's. One found: Highbridge Capital is directly and ultimately consolidated by JP Morgan Chase. It is registered as document GLEIF-RR-SK6WG1E6ZYO1H0HHS346-8I5DZWZKVSZI1NUHU748 (registry_record, no date, since the record's reported period starts in 2023, long after the ownership did) and cited on a new medium-confidence financial connection. Registry 576 to 577 documents, 619 to 620 connections.
- Published: LEIs, and per relationship the two LEIs, direct or ultimate, status, reported period, registration and corroboration level. No addresses. `enrichment_allowlist.GLEIF_DOCUMENT` lists the document fields and `check_site_data.py` fails on others and on address-shaped text.
- Cache: the relationship responses already in the shared cache were all empty (cached as "no parent"), which was wrong for at least one bank; they were dropped and fetched again.
- Notes for later: `victoria_secret` gets the LEI of the company spun off in 2021 (Wikidata's); `credit_suisse` keeps its retired LEI, which has no parent record. Settling the `ubs` row may add parent links on a rerun.

