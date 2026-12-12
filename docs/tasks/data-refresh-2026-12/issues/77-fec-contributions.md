# 77 — FEC campaign contributions as a source

Type: task
Status: ready-for-human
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

## Comments

**2026-12-10.** First pass in; needs a human pass over the review list.

- Access: FEC bulk files (`indivYY`, `cmYY`, `cnYY` per two-year cycle), no key. The OpenFEC API's `DEMO_KEY` allowed 10 requests, too few for a sweep, so it is not used and no key is needed. Cycles 1990-2020 (16 cycles, about 10 GB), cached in the shared cache `fec/<cycle>/` with each file's sha256 and Last-Modified; the surname-prefiltered rows are cached too, so `just fec --offline` re-runs in under a minute.
- Source: SRC-026 (SRC-025 is the IRS Form 990 source) (`evidence`, `id_overlay`), public domain, attribution "Federal Election Commission (https://www.fec.gov)", added to all six attribution lists. The licence records the 52 U.S.C. 30111(a)(4) bar on soliciting or commercial use of contributor data.
- Scope, kept small: 41 Person entities typed FinancialEnabler, Politician, GovernmentOfficial, Prosecutor, LegalProtection or CoreNetwork, minus those whose Wikidata citizenship excludes the United States.
- Rules (in the `scripts/fec_sweep.py` docstring): exact first name and surname (aliases included; middle names must agree when both sides have one; Jr/Sr kept apart), plus an employer or occupation word from the entity's role or Wikidata employers. Connected organisations, city, place names (US states and large cities, also inside employer names), own-name words and generic words never corroborate.
- Duplicates (maintainer decision), removed before rows are accepted or aggregated: one row per SUB_ID; memo rows skipped; rows to one committee with the same date and amount from more than one filing keep only the latest filing (59 superseded rows dropped across all name matches); an earmarked contribution passed through a conduit (ActBlue, WinRed) is counted once, at the final recipient (1,963 conduit rows dropped against the recipient's own row, 371 with no recipient row moved to the recipient). Rows without a filing ID (older cycles) cannot be matched to amendments this way and are all kept.
- Counts: 41 entities checked, 39 with name matches, 13 auto-accepted (667 contributions after de-duplication), 26 left entirely to review, and 13 accepted entities with leftover uncorroborated rows also listed. Total 39 entities in `docs/sources/fec-review.tsv` (id, cycles, row counts, reason; no addresses, cities, employers or occupations). `just fec --offline --inspect <entity>` prints one entity's held-back rows to stdout for review; that output has employers and states, so keep it out of tracked files.
- Aggregation (maintainer decision): one `financial_record` document per person and election cycle, 84 documents, cited on the person; the registry goes from 493 to 577 documents. Each holds the cycle, contribution count, total, first and last date, the top recipients by amount (committee name, ID and amount; up to 10, then an "other committees" total) and every underlying FEC filing ID (FILE_NUM) and record ID (SUB_ID; FILE_NUM is blank in older cycles; both are allowlisted), so each contribution stays traceable. Committee names come from that cycle's committee master, so a committee that later renamed itself shows the name in that file.
- Candidate IDs: a name match alone wrote a namesake's ID for one politician in a dry run, so `fec_ids.cue` now writes an ID only when Wikidata P1839 confirms it. Result: 2 IDs written (`trump`, `bill_richardson`); 3 politicians in review.
- Connections: 1 new `connection_details` entry (contribution to a candidate entity's principal committee), confidence `low`, with the FEC document as evidence.
- Privacy: `enrichment_allowlist.py` lists the published FEC fields (`FEC_DOCUMENT`, `FEC_ROW`) and a never-list. `check_site_data.py` fails on unlisted keys in FEC documents, never-list keys and ZIP- or street-shaped text, and the sweep refuses to write if its own output trips those rules. Tests are in `test_check_site_data.py`. `just check` passes.
- Verification against the OpenFEC API (`schedule_a`, `DEMO_KEY`, 3 person, committee and cycle totals, checked before the per-cycle aggregation; the de-duplication they test is unchanged): one matched exactly (same row, amount and filing, with the API's memo rows excluded). In the other two, the API lists the same contribution once per amended filing (4 and 2 versions, same date and amount); the aggregate counts it once, from the latest filing, as the amendment rule intends.
- For review: large name-only groups (common names) need a person to decide, and some entities have no employer word in the graph at all, so all their rows went to review.

**2026-12-12.** Middle-initial check on accepted rows (more conservative; it only moves rows from accepted to review).

- Rule: the name rule ignores a middle initial that only the FEC row has, so a row with an employer match could carry a different initial from the person's. A corroborated row is now accepted only if its middle initial, when it has one, agrees with the person's. The person's initial comes from the entity name or an alias; when neither has one, it is the most common initial among that entity's corroborated rows (on a tie, none, and every corroborated row with an initial goes to review). Honorifics and titles in the middle slot (MR, HON, THE HONORABLE, PROFESSOR) are not initials. The cached Wikidata data the sweep reads has no given names, so Wikidata is not used for this.
- Result (`just fec --offline`): 2 rows moved to review, 1 each for `howard_lutnick` (1996 cycle) and `leon_black` (2012 cycle). No document dropped: still 84 documents, 13 auto-accepted entities, 665 contributions (was 667); the two affected documents now show one contribution fewer. The review list has a new line per entity with the reason. Nothing moved for `trump`: the example with a different initial there is in the review list, not the accepted rows. Site and README figures unchanged.
- Tests: `scripts/test_fec_sweep.py` (`just fec-test`, in `just check` and CI), including a check that accepted rows are always a subset of the rows the employer rule corroborates.

**2026-12-12 (review).** Maintainer decisions on the review list applied.

- Mechanism: a new hand-curated file, `fec_review.cue`, which `scripts/fec_sweep.py` reads and never writes. Decisions are per row group as `just fec --offline --inspect <entity>` prints it (name as filed, employer, occupation, state). A group is named by a 16-character sha256 prefix of those four fields, so the tracked file holds no employer, occupation, address, city or ZIP code; each entry also records the group's row count and cycles, and the sweep warns when the data no longer matches. Accepted groups enter as they stand (the middle-initial rule does not apply to a group a person checked); rejected groups never enter and are listed as rejected in `docs/sources/fec-review.tsv`. Every other row follows the existing rules.
- Accepted: the groups whose employer or occupation names an employer or office already in the graph (role text, Wikidata employer or position held). 173 groups, 394 rows, 53 new documents (registry 579 to 632): `acosta` 2 rows, 2 documents; `andrew_farkas` 55, 9; `bill_barr` 1, 0 (added to an existing document); `bill_clinton` 5, 3; `bill_richardson` 11, 7; `george_mitchell` 6, 4; `kushner` 8, 3; `leon_black` 2, 0; `mort_zuckerman` 3, 2; `obama` 3, 2; `paul_cassell` 1, 1; `steve_cohen` 7, 1; `trump` 255, 15; `wexner` 35, 4. Accepted rows in all: 1,059 (was 665), 137 documents (was 84), 24 entities with documents (was 13).
- Rejected (namesakes with a contrary employer, occupation or middle initial, and two rows that name a spouse): 569 groups, 2,258 rows across 21 entities (`acosta`, `andrew_farkas`, `bill_barr`, `bill_clinton`, `bill_richardson`, `brad_edwards`, `epstein`, `geoffrey_berman`, `george_mitchell`, `howard_lutnick`, `james_comey`, `josh_harris`, `ken_starr`, `leon_black`, `paul_cassell`, `peter_thiel`, `philippe_laffont`, `richard_kahn`, `robert_mueller`, `steve_cohen`, `trump`). Only groups the review named were rejected; summary items such as "and others" were not.
- Candidate IDs: `fec_candidate` may now hold a list (`vocab.cue`, with an ID pattern). Recorded by hand in `fec_review.cue`, each with a note that it was checked against the FEC candidate master on 2026-12-12: `bill_clinton` P20000642, `george_mitchell` S2ME00026, `obama` P80003338 and S4IL00180. The sweep writes them to `fec_ids.cue` as recorded, and `cue vet` fails if the overlay ever lacks one. `trump` and `bill_richardson` keep their Wikidata-confirmed IDs.
- Connections: with the new candidate IDs and accepted rows, `connection_details` entries from FEC documents go from 1 to 6 (confidence `low`, FEC document as evidence); two more connected pairs now cite a document (232 without one after merging the current main).
- Sweep fix: the check that refuses to write when a contributor ZIP code appears in a document matched the five digits inside a committee ID; it now matches a ZIP code only as a number of its own. The site-data check is unchanged.
- Still in review: every group marked likely or needs-human (no corroborating field, or an employer known only from outside the graph), all name-only groups of common names, and the namesake groups the review described only in summary. Left in review on purpose: two 2020 `trump` groups filed from DC (blank or not employed), whose place fits him; and groups that differ from the review's wording (abbreviated or differently spelled employers, a state other than the one named). 38 entities still have rows in review (`paul_cassell` has none left).
- Tests: `scripts/test_fec_sweep.py` covers accepted and rejected groups, stale decisions, hand-recorded candidate IDs and the ZIP check. `just check` passes.
