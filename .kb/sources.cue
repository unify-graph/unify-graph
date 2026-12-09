// Source registry — external data sources for entity enrichment
package kb

import "quicue.ca/kg/ext@v0"

_sources: {
	src001: ext.#SourceFile & {
		id:          "SRC-001"
		file:        "https://www.justice.gov/epstein/doj-disclosures"
		format:      "json"
		origin:      "doj-efta"
		description: "DOJ Epstein Library — 3.5M pages across Data Sets 1-12, released under EFTA Transparency Act"
		extracted_at: "2026-01-30"
	}

	src002: ext.#SourceFile & {
		id:          "SRC-002"
		file:        "https://www.epsteininvestigation.org/api/download/entities"
		format:      "csv"
		origin:      "epstein-archive"
		description: "Epstein Document Archive — 207K docs, 23K entities, 3K flights. Free API, no auth."
	}

	src003: ext.#SourceFile & {
		id:          "SRC-003"
		file:        "https://epsteinexposed.com/api-docs"
		format:      "json"
		origin:      "epstein-exposed"
		description: "Epstein Exposed — 2.1M docs, 1,480 persons, 1,700 flights. Free API, no auth."
	}

	src004: ext.#SourceFile & {
		id:          "SRC-004"
		file:        "https://github.com/rhowardstone/Epstein-research-data"
		format:      "csv"
		origin:      "rhowardstone"
		description: "Structured forensic analysis of 218GB DOJ release — 524 entities, 2,096 connections (v3.0 counts). Licence now CC BY-NC-SA 4.0 (LICENSE file, checked 2026-12-09), not public domain: attribution, non-commercial, share-alike. v6 (2026-11-22) has 1,614 persons. Internal use OK; publish IDs only (ADR-009, 2026-12-09): only bare IDs plus attribution are published, and the site stays CC BY 4.0. v6 is a lead, not an extraction: published facts must rest on a non-NC extraction or a primary DOJ or court document. v3.0-era IDs stay. A request to relicense is in a private file."
	}

	src005: ext.#SourceFile & {
		id:          "SRC-005"
		file:        "https://oversight.house.gov/release/oversight-committee-releases-epstein-records-provided-by-the-department-of-justice/"
		format:      "json"
		origin:      "house-oversight"
		description: "House Oversight Committee — 33K pages from DOJ + 20K from Epstein Estate"
	}

	src006: ext.#SourceFile & {
		id:          "SRC-006"
		file:        "grand-jury-transcripts"
		format:      "json"
		origin:      "court-records"
		description: "Grand jury transcripts unsealed from 3 courts: SDNY 2019, Maxwell 2020, FL 2005/2007"
	}

	src007: ext.#SourceFile & {
		id:          "SRC-007"
		file:        "duggan-evidence"
		format:      "json"
		origin:      "dugganusa"
		description: "DugganUSA EFTA API — 335 citations across 132 entities. Already integrated."
	}

	src008: ext.#SourceFile & {
		id:          "SRC-008"
		file:        "opensanctions-yente"
		format:      "json"
		origin:      "opensanctions"
		description: "OpenSanctions via self-hosted yente — 64/132 matched. Needs re-sweep post-Transparency Act. Data is non-commercial (civic manifest). Internal use OK; publish IDs only (ADR-009, 2026-12-09)."
	}

	src009: ext.#SourceFile & {
		id:          "SRC-009"
		file:        "littlesis-api"
		format:      "json"
		origin:      "littlesis"
		description: "LittleSis power network DB — 81/88 people matched. Needs re-sweep."
	}

	src010: ext.#SourceFile & {
		id:          "SRC-010"
		file:        "wikidata-sparql"
		format:      "json"
		origin:      "wikidata"
		description: "Wikidata QIDs — 114/132 matched. Needs re-sweep for new QIDs post-Transparency Act."
	}

	src011: ext.#SourceFile & {
		id:          "SRC-011"
		file:        "courtlistener-api"
		format:      "json"
		origin:      "courtlistener"
		description: "CourtListener — 6 cases, 7 entity IDs. Needs re-sweep for new filings (habeas, grand jury unsealing)."
	}

	// Candidate sources added 2026-12-09 (see docs/sources/README.md). Not yet
	// integrated; URLs are entry points, not confirmed for the Apr–Dec 2026 window.

	src012: ext.#SourceFile & {
		id:          "SRC-012"
		file:        "https://www.mypalmbeachclerk.com/"
		format:      "pdf"
		origin:      "palm-beach-clerk"
		description: "Palm Beach County Clerk — 2006 state grand jury records, released 2024 by court order. Official copy of the FL grand jury material in SRC-006. Priority: now."
	}

	src013: ext.#SourceFile & {
		id:          "SRC-013"
		file:        "courtlistener:flsd:9:08-cv-80736"
		format:      "json"
		origin:      "courtlistener"
		description: "Doe v. United States (S.D. Fla.) — Crime Victims' Rights Act challenge to the 2008 non-prosecution agreement. Names prosecutors and counsel. Priority: now."
	}

	src014: ext.#SourceFile & {
		id:          "SRC-014"
		file:        "courtlistener:ca2+scotus:maxwell-appeal"
		format:      "json"
		origin:      "courtlistener"
		description: "US v. Maxwell appeal — 2nd Circuit and Supreme Court orders, plus later sentence or custody filings. Priority: later."
	}

	src015: ext.#SourceFile & {
		id:          "SRC-015"
		file:        "https://www.justice.gov/opr"
		format:      "pdf"
		origin:      "doj-opr-oig"
		description: "DOJ OPR report on the 2008 non-prosecution agreement (2020) and DOJ OIG report on Epstein's death in jail (2023, oig.justice.gov). Official findings naming officials. Priority: later."
	}

	src016: ext.#SourceFile & {
		id:          "SRC-016"
		file:        "https://www.finance.senate.gov/"
		format:      "pdf"
		origin:      "senate-finance"
		description: "Senate Finance Committee (Wyden) — Treasury suspicious-activity report and bank-record findings; touches financial institutions. Priority: now."
	}

	src017: ext.#SourceFile & {
		id:          "SRC-017"
		file:        "usvi-superior-court:epstein-estate-probate"
		format:      "pdf"
		origin:      "usvi-courts"
		description: "USVI Superior Court probate and estate filings — co-executors, payouts, victims' compensation fund. Little online access. Priority: later."
	}

	src018: ext.#SourceFile & {
		id:          "SRC-018"
		file:        "https://registry.faa.gov/database/ReleasableAircraft.zip"
		format:      "csv"
		origin:      "faa-registry"
		description: "FAA releasable aircraft database (bulk) — ownership history for Epstein-linked tail numbers; supports flight-log edges. Priority: now."
	}

	src019: ext.#SourceFile & {
		id:          "SRC-019"
		file:        "https://www.sec.gov/edgar"
		format:      "json"
		origin:      "sec-edgar"
		description: "SEC EDGAR — filings for financial organizations already in the graph. Full API. Priority: later."
	}

	src020: ext.#SourceFile & {
		id:          "SRC-020"
		file:        "https://www.muckrock.com/"
		format:      "pdf"
		origin:      "muckrock"
		description: "MuckRock — FOIA results from the FBI and Bureau of Prisons that never reach vault.fbi.gov. Priority: later."
	}

	src021: ext.#SourceFile & {
		id:          "SRC-021"
		file:        "https://web.archive.org/cdx/search/cdx"
		format:      "json"
		origin:      "archive-mirrors"
		description: "Internet Archive (Wayback lookup API) and DocumentCloud mirrors of the DOJ data sets (SRC-001) — fallback copies and a way to diff DOJ replacements or removals. Priority: now."
	}
}
