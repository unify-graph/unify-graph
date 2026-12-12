# 89 — UK Companies House for UK organisations

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

UK Companies House publishes company records, filings and officer appointments under the Open Government Licence, with a free API (key required) and bulk company data.

- Register the source in `.kb/sources.cue` (ID overlay plus evidence; licence OGL v3; attribution Companies House) with script and overlays.
- A sweep for UK organisations in the graph: company number, status, incorporation and dissolution dates, registered filings as documents where relevant.
- Officer appointments: only link officers who are already person entities, matched conservatively (name plus a corroborating field); never publish officers' residential addresses, dates of birth or other personal details, and add these fields to the site-data guard. Others go to a review list, not the graph.
- If the API key is needed, read it from an env file outside the repository and never print it; if none is available, use the bulk company data only and record that officers are deferred.

## Done when

- Source registered; UK organisations carry company numbers and dated facts
- No personal details of officers in published data (enforced by the site-data guard)
- `just check` passes

## Comments

**2026-12-11:** Source registered as SRC-028 (Companies House Free Company Data Product, Open Government Licence v3.0; roles evidence and ID overlay). `scripts/companies_house_sweep.py` (`just companies-house`) reads the monthly bulk snapshot of live companies (2026-12-10) from the shared cache and writes `companies_house_ids.cue`, `companies_house_documents.cue` and `docs/sources/companies-house-review.tsv`.

- Checked 37 organisations; 3 are UK-linked by Wikidata. Matched 2: Barclays (BARCLAYS PLC, 00048839, incorporated 1896-07-20) and HSBC (HSBC HOLDINGS PLC, 00617987, incorporated 1959-01-01). Each carries `external_ids.uk_company` and one `registry_record` document (`UKCH-<number>`: name, category, status, incorporation date, SIC codes) cited as documentary evidence. Documents: 576 to 578.
- Matching rule: a number is written only when Wikidata P2622 on the entity lists it and the company's current name equals the entity name after normalisation (legal-form words stripped; for a Wikidata-confirmed number one trailing HOLDINGS or GROUP too), with no date contradiction. Name-only hits are never accepted.
- Review list: 8 rows for 7 entities (BARCLAYS BANK PLC, a second Wikidata number for Barclays; exact-name or previous-name namesakes for Blockstream, Dechert, HSBC, Kyara, Palantir and Wells Fargo). Morgan Stanley is UK-linked only by its Wikidata country and has no Companies House ID; left unmatched.
- Privacy: registered office addresses are never read into a row. The site-data guard now holds Companies House documents to an allowlist (`CH_DOCUMENT`), rejects officer and address keys at any depth (`CH_NEVER`: date of birth in any form, nationality, residential and service addresses, country of residence, occupation, registered office fields) and UK-postcode-shaped text, with tests.
- Deferred: officer appointments and filings as documents. Both need the Companies House REST API and a key; none was available, so this pass uses the bulk data only. Dissolution dates are mostly absent because the bulk file lists live companies only.
