# 23 — SEC EDGAR overlay

Type: task
Status: done
Blocked by: 09, 10

Spec: [spec.md](../spec.md)

## What

ADR-006, SRC-019. SEC EDGAR CIK overlay for organisations in the graph.

- Match organisations (name + aliases) against EDGAR company tickers/CIK JSON, then write `sec_ids.cue` with `external_ids.sec_cik`.
- Confirm fuzzy matches by hand and list them in Comments.
- Evidence (specific filings) is optional in this ticket. If added, register them as `#Document` with doc_type `financial_record`.
- The SEC requires a descriptive User-Agent. Use a generic project contact, never a personal email.

## Done when

- `sec_ids.cue` generated; match list in Comments
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — blocked

SEC returned 403 ("Request Rate Threshold Exceeded") to `User-Agent: unify-graph research (contact via project repo)`. SEC expects the form "Name email@domain". Nothing was committed.

Options:
- **(recommended)** Take CIKs from Wikidata P5531 (CC0) through the QIDs we already hold. No SEC call, no email.
- A role or project email for the User-Agent.
- Download `company_tickers.json` by hand into the cache.

Notes:
- 34 Organization entities.
- `company_tickers.json` lists only currently listed companies, so Bear Stearns, Credit Suisse and pre-2021 Victoria's Secret are absent.
- Apollo has two CIKs (the pre-2022 LLC and the current Inc.); a human picks one.
- Generic names such as "Southern Trust" need a human check.

### 2026-12-09 — unblocked; new approach (maintainer decision)

- **User-Agent:** read `SEC_USER_AGENT` from `a local env file outside the repo` (mode 600, outside the repo). Add a `just sec` recipe that sources it, and fail clearly if it's missing. Never commit, log or print the value.
- **EDGAR is the main source.** Use `company_tickers.json` plus EDGAR company search for private filers (Form D, 13F, broker-dealers). Stay at ≤ 10 requests/s, with a cache.
- **Wikidata P5531 is the cross-check.** 14 organisations have it today (query of 2026-12-09). Write an ID automatically only when EDGAR and Wikidata agree, or when EDGAR has an exact, unique normalised name match and Wikidata has none. Put disagreements and multi-CIK cases (Apollo, Credit Suisse) in Comments for a human.
- Filings as `#Document`s (doc_type `financial_record`) stay optional, and only where they're cleanly addressable.

### 2026-12-09 — done

`just sec` runs `scripts/sec_edgar.py`. The recipe loads `SEC_USER_AGENT` from `a local env file outside the repo`, and the script exits if the variable is unset. The value is never printed or written. Responses are cached under `.cache/sec/` (gitignored), keyed by query or CIK. Requests are spaced at least 0.15 s apart. EDGAR sources: `company_tickers.json`, efts company search, browse-edgar prefix search (a single-company hit comes back as that company's filings feed and is parsed as one result), and `submissions/CIK*.json` for current and former names and addresses. Wikidata P5531 comes from `wbgetentities`, because WDQS was rate-limiting. Names are matched with `_match.Matcher` after stripping EDGAR state tags and legal-form suffixes (inc, corp, llc, plc, ag, …). "co", "company", "group", "capital" and "management" are kept, so funds and subsidiaries don't collapse onto parents. No entities, candidates or `#Document`s were added.

**Auto-written to `sec_ids.cue` (14)**

With one Wikidata CIK, an ID is written only if the EDGAR records with an exact matching name include that CIK. If none of them is that CIK, it's a disagreement and goes to a human.

EDGAR and Wikidata agree (the EDGAR submissions record carries the entity name, current or former):
- bank_of_america 0000070858 BANK OF AMERICA CORP
- deutsche_bank 0001022437 DEUTSCHE BANK AG
- financial_trust 0001525605 Financial Trust Company, Inc. (St. Thomas, VI)
- goldman_sachs 0000886982 GOLDMAN SACHS GROUP INC
- hsbc 0001089113 HSBC HOLDINGS PLC
- jp_morgan 0000019617 JPMORGAN CHASE & CO
- l_brands 0000701985 Bath & Body Works, Inc. (formerly L Brands)
- morgan_stanley 0000895421 MORGAN STANLEY
- palantir 0001321655 Palantir Technologies Inc.
- wells_fargo 0000072971 WELLS FARGO & COMPANY

EDGAR exact unique match, no Wikidata P5531 (entity has a QID and isn't a shell or foundation):
- barclays 0000312069 BARCLAYS PLC
- blockstream 0001621139 BlockStream Corp (Montréal). Worth a glance: unique and exact, but the name is short.
- coatue_management 0001135730 COATUE MANAGEMENT LLC
- dechert_llp 0000894579 DECHERT LLP

**Needs a human (10)**
- ubs: disagreement. Wikidata has 0001610520 UBS Group AG (the holding company), while EDGAR's exact "UBS" matches are 0001114446 UBS AG (Zurich) and 0001076958 UBS AG/NY. A human picks the holding company or the bank.
- apollo: Wikidata has two CIKs, 0001411494 Apollo Asset Management, Inc. (the pre-2022 entity) and 0001858681 Apollo Global Management, Inc. (current).
- credit_suisse: Wikidata has two CIKs, 0001159510 CREDIT SUISSE GROUP AG and 0001321482 CREDIT SUISSE.
- victoria_secret: EDGAR and Wikidata agree on 0001856437 Victoria's Secret & Co., the 2021 spin-off. The graph entity is the pre-2021 L Brands subsidiary, which had no CIK of its own, so it was held.
- highbridge_capital: the exact hit is 0000886925 HIGHBRIDGE CAPITAL CORPORATION (Grand Cayman), a fund vehicle. The manager, Highbridge Capital Management, may be the better target. Held.
- bear_stearns: fuzzy only, 0000918134 BEAR STEARNS & CO INC (the broker-dealer). The parent, BEAR STEARNS COMPANIES INC (0000777001, seen in EDGAR search), is the likely pick.
- cantor_fitzgerald: tie between 0000017018 CANTOR FITZGERALD & CO. and 0001127534 CANTOR FITZGERALD & CO.
- blockchain_capital: fuzzy only, 0001808666 Blockchain Capital V, LP (a fund, not the firm).
- honeycomb: exact match 0001604374 HoneyComb Corp (Wilsonville, OR). The entity has no QID and the name is generic, so this is almost certainly a different company. Not written.
- southern_trust: fuzzy only, 0000073124 NORTHERN TRUST CORP. Wrong company; reject.

**No CIK found (13):** butterfly_trust, citibank. EDGAR has several "Citibank, N.A." CIKs, for example 0000036684, 0000928158 and 0001541816. "N.A." is not stripped, so none of them matched exactly; a human can pick one if wanted., clinton_foundation, couq_foundation, dalton_school, gratitude_america, harvard_university, kyara, liquid_funding, mc2_agency, rothschild_geneva, terramar, valar_ventures.

