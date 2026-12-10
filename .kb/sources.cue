// Source registry — external data sources for entity enrichment
package kb

import "quicue.ca/kg/ext@v0"

// #Source extends the vendored ext.#SourceFile (a closed definition) with the
// intake fields from ADR-005, ADR-006, ADR-008 and ADR-009. Embedding keeps the
// result closed, so a misspelt field is still rejected. (v0.18: the `...` after the
// embed opens ext.#SourceFile; #Source itself is a definition and stays closed.) Don't edit the vendored
// kg types; add fields here.
// extraction (ADR-013): corroborates candidates only (ADR-004 rule 2). It cites
// no evidence, emits no #Document stubs and raises no candidates.
#SourceRole: "id_overlay" | "evidence" | "candidate_feed" | "mirror" | "extraction"

#Source: {
	ext.#SourceFile...

	// What the source may contribute (GLOSSARY: source role). At least one.
	role: [#SourceRole, ...#SourceRole]
	// active, or defunct: the access point no longer works and any ID overlay
	// stays frozen (ADR-005). A deferred source is still "active"; its
	// description says it is deferred.
	// Defaults to "active" (ticket 35): with no concrete status, the
	// `if status == "defunct"` below can't resolve, and under kb-vet's
	// -c=false the closedness check was skipped with it, so an unknown or
	// misspelt field got through. Every source sets status explicitly.
	status: *"active" | "defunct"
	// Licence or terms as recorded on the checked date. "unverified" means
	// nobody has checked the terms yet.
	licence: string & !=""
	// Credit line to show wherever the source's IDs are published.
	attribution?: string & !=""

	// Defunct sources only: when it stopped, the archived copies the frozen
	// overlay was read from, and the date of that frozen data (ADR-005, ADR-008).
	defunct_since?: string
	snapshots?:     [...string]
	last_verified?: =~"^\\d{4}-\\d{2}-\\d{2}$"
	if status == "defunct" {
		snapshots:     [_, ...]
		last_verified: _
	}
}

_sources: [_]: #Source

_sources: {
	src001: {
		id:           "SRC-001"
		file:         "https://www.justice.gov/epstein/doj-disclosures"
		format:       "json"
		origin:       "doj-efta"
		role:         ["evidence"]
		status:       "active"
		licence:      "US government work (public domain)"
		description:  "DOJ Epstein Library — 3.5M pages across Data Sets 1-12, released under EFTA Transparency Act"
		extracted_at: "2026-01-30"
	}

	src002: {
		id:            "SRC-002"
		file:          "https://www.epsteininvestigation.org/api/download/entities"
		format:        "csv"
		origin:        "epstein-archive"
		role:          ["id_overlay"]
		status:        "defunct"
		licence:       "No named licence. Own terms (Wayback 2026-02-15 /download, 2026-02-17 /developers): free to use for research, journalism, academic work or any other lawful purpose; attribution requested (checked 2026-12-09). Only the frozen name IDs in epstein_archive_ids.cue are kept"
		attribution:   "Epstein Document Archive (epsteininvestigation.org)"
		defunct_since: "2026-05 (retired between 2026-05-27 and 2026-05-29; every /api path now 308s to the retirement notice)"
		last_verified: "2026-02-15"
		snapshots: [
			"https://web.archive.org/web/20260215114518id_/https://www.epsteininvestigation.org/api/download/entities",
			"https://web.archive.org/web/20260215114517id_/https://www.epsteininvestigation.org/api/download/flights",
			"https://web.archive.org/web/20260215114517id_/https://www.epsteininvestigation.org/api/download/relationships",
			"https://web.archive.org/web/20260215114517id_/https://www.epsteininvestigation.org/api/download/emails",
			"https://web.archive.org/web/20260529154920/https://epsteininvestigation.org/",
		]
		description: "Epstein Document Archive — retired May 2026, no successor dataset (ADR-008). The ID overlay (54 entities) is frozen and was read from the 2026-02-15 Wayback captures listed in snapshots. It is not re-ingested; a successor would be a new source ID."
	}

	src003: {
		id:          "SRC-003"
		file:        "https://epsteinexposed.com/api/v2/export/persons"
		format:      "csv"
		origin:      "epstein-exposed"
		role:        ["id_overlay", "candidate_feed"]
		status:      "active"
		licence:     "Public Interest — Attribution Requested (API licence field; site terms updated 2026-02-17)"
		attribution: "Epstein Exposed (https://epsteinexposed.com)"
		description: "Epstein Exposed — API v2 (anonymous, 100 req/h) with anonymous CSV exports; 1,850 persons on 2026-12-09. The sweep reads the /api/v2/export/persons CSV (ADR-008, ticket 16; fetched 2026-12-09, 1,850 rows). 86 of 135 entities carry an ID."
	}

	src004: {
		id:          "SRC-004"
		file:        "https://github.com/rhowardstone/Epstein-research-data"
		format:      "csv"
		origin:      "rhowardstone"
		role:        ["id_overlay", "candidate_feed"]
		status:      "active"
		licence:     "CC BY-NC-SA 4.0 (LICENSE file, checked 2026-12-09). Internal use; publish IDs only (ADR-009)"
		attribution: "Person slugs from Epstein-research-data by Rye Howard-Stone (https://github.com/rhowardstone/Epstein-research-data), now CC BY-NC-SA 4.0. unify-graph reuses identifiers only, matched against v3.0."
		description: "Structured forensic analysis of the 218GB DOJ release — 606 curated entities, 1,614-person registry (v6, 2026-11-22). Was public domain up to v3.0; now CC BY-NC-SA 4.0: attribution, non-commercial, share-alike. Internal use OK; publish IDs only (ADR-009): only bare IDs plus attribution are published, and the site stays CC BY 4.0. v6 is leads-only, not an extraction: published facts must rest on a non-NC extraction or a primary DOJ or court document. The v3.0-era IDs (82 of 135 entities) stay. Connections and annotations are not imported (ADR-008). A relicensing request to the maintainer is drafted privately, outside the repo."
	}

	src005: {
		id:          "SRC-005"
		file:        "https://oversight.house.gov/release/oversight-committee-releases-epstein-records-provided-by-the-department-of-justice/"
		format:      "json"
		origin:      "house-oversight"
		role:        ["evidence"]
		status:      "active"
		licence:     "US government work (public domain)"
		description: "House Oversight Committee — 33K pages from DOJ + 20K from Epstein Estate, plus 16 transcripts and the majority report (May–Nov 2026). One #Document per item, keyed by HOUSE_OVERSIGHT_ Bates ID or a URL slug (ADR-008)."
	}

	src006: {
		id:          "SRC-006"
		file:        "grand-jury-transcripts"
		format:      "json"
		origin:      "court-records"
		role:        ["evidence"]
		status:      "active"
		licence:     "public court records"
		description: "Grand jury transcripts unsealed from 3 courts: SDNY 2019, Maxwell 2020, FL 2005/2007. A subset of SRC-001 (DOJ Court Records, EFTA-numbered): tagged doc_type grand_jury_transcript on SRC-001 documents, not a separate sweep (ADR-008, ticket 20)."
	}

	src007: {
		id:          "SRC-007"
		file:        "duggan-evidence"
		format:      "json"
		origin:      "dugganusa"
		role:        ["evidence"]
		status:      "active"
		licence:     "no open licence; DRAFT terms only (analytics.dugganusa.com/terms, 'pending legal review', checked 2026-12-09). Published on a facts-only basis (ADR-010): EFTA IDs (DOJ identifiers), which DOJ document mentions which entity, and document-type labels; never DugganUSA text. Attribute."
		description: "DugganUSA EFTA API — duggan_evidence.cue holds 313 EFTA citations across 121 of 135 entities (counted 2026-12-09). Already integrated."
	}

	src008: {
		id:          "SRC-008"
		file:        "opensanctions-yente"
		format:      "json"
		origin:      "opensanctions"
		role:        ["id_overlay"]
		status:      "active"
		licence:     "CC BY-NC 4.0 (opensanctions.org/licensing; dataset default 20261209125437-tfx via yente civic manifest; checked 2026-12-09). Internal use; publish IDs only (ADR-009)"
		attribution: "OpenSanctions (https://www.opensanctions.org)"
		description: "OpenSanctions via self-hosted yente — 59 of 135 entities matched, 5 awaiting review. Needs re-sweep post-Transparency Act. Data is non-commercial (civic manifest). Internal use OK; publish IDs only (ADR-009, 2026-12-09)."
	}

	src009: {
		id:          "SRC-009"
		file:        "littlesis-api"
		format:      "json"
		origin:      "littlesis"
		role:        ["id_overlay"]
		status:      "active"
		licence:     "CC BY-SA 4.0 (LittleSis Terms of Use and API meta, littlesis-rails@62d7fb0; checked 2026-12-09). Publish bare IDs only: LittleSis properties would make the published dataset a ShareAlike adaptation"
		attribution: "LittleSis (https://littlesis.org)"
		description: "LittleSis power network DB — 88 of 135 entities matched (sweep 2026-12-09; reviewed, see reconcile_review.littlesis)."
	}

	src010: {
		id:          "SRC-010"
		file:        "wikidata-sparql"
		format:      "json"
		origin:      "wikidata"
		role:        ["id_overlay"]
		status:      "active"
		licence:     "CC0 1.0 (Wikidata structured data)"
		description: "Wikidata QIDs — 115 of 135 entities matched. Needs re-sweep for new QIDs post-Transparency Act."
	}

	src011: {
		id:          "SRC-011"
		file:        "courtlistener-api"
		format:      "json"
		origin:      "courtlistener"
		role:        ["evidence", "id_overlay"]
		status:      "active"
		licence:     "public court records; CourtListener bulk data under Public Domain Mark 1.0 (help/api/bulk-data). API terms (ToS last modified 2026-07-29) name no data licence and bar FCRA-type eligibility uses (checked 2026-12-09)"
		description: "CourtListener — re-swept 2026-12-09 (ticket 25, `just courtlistener`): 11 dockets incl. the 2026 cases (Phang v. Blanche, New Mexico v. DOJ, Doe v. FirstBank PR, Black v. House Oversight; ADR-008), 17 key filings in courtlistener_documents.cue, docket IDs on 8 party entities, plus 6 legacy opinion clusters. API v4 needs a token (COURTLISTENER_TOKEN)."
	}

	// Sources added 2026-12-09 (see docs/sources/README.md). Not yet
	// integrated; URLs are entry points, not confirmed for the Apr–Dec 2026 window.
	// Roles from ADR-006.

	src012: {
		id:          "SRC-012"
		file:        "https://www.mypalmbeachclerk.com/"
		format:      "pdf"
		origin:      "palm-beach-clerk"
		role:        ["evidence"]
		status:      "active"
		licence:     "public court records"
		description: "Palm Beach County Clerk — 2006 state grand jury records, released 2024 by court order. Official copy of the FL grand jury material in SRC-006. Deferred: the clerk blocks automated clients; use DOJ's EFTA re-hosts (ADR-008)."
	}

	src013: {
		id:          "SRC-013"
		file:        "courtlistener:flsd:9:08-cv-80736"
		format:      "json"
		origin:      "courtlistener"
		role:        ["evidence", "id_overlay"]
		status:      "active"
		licence:     "public court records"
		description: "Doe v. United States (S.D. Fla.) — Crime Victims' Rights Act challenge to the 2008 non-prosecution agreement. Names prosecutors and counsel. ID overlay is CourtListener IDs. Priority: now."
	}

	src014: {
		id:          "SRC-014"
		file:        "courtlistener:ca2+scotus:maxwell-appeal"
		format:      "json"
		origin:      "courtlistener"
		role:        ["evidence"]
		status:      "active"
		licence:     "public court records"
		description: "US v. Maxwell appeal — 2nd Circuit and Supreme Court orders, plus later sentence or custody filings. Priority: later."
	}

	src015: {
		id:          "SRC-015"
		file:        "https://www.justice.gov/opr"
		format:      "pdf"
		origin:      "doj-opr-oig"
		role:        ["evidence"]
		status:      "active"
		licence:     "US government work (public domain)"
		description: "DOJ OPR report on the 2008 non-prosecution agreement (2020) and DOJ OIG report on Epstein's death in jail (2023, oig.justice.gov). Official findings naming officials. Deferred to a later refresh."
	}

	src016: {
		id:          "SRC-016"
		file:        "https://www.finance.senate.gov/"
		format:      "pdf"
		origin:      "senate-finance"
		role:        ["evidence"]
		status:      "active"
		licence:     "US government work (public domain)"
		description: "Senate Finance Committee (Wyden) — Treasury suspicious-activity report and bank-record findings, including the 'Looking the Other Way' report (2026-08-04, ADR-008); touches financial institutions. Priority: now."
	}

	src017: {
		id:          "SRC-017"
		file:        "usvi-superior-court:epstein-estate-probate"
		format:      "pdf"
		origin:      "usvi-courts"
		role:        ["evidence"]
		status:      "active"
		licence:     "public court records"
		description: "USVI Superior Court probate and estate filings — co-executors, payouts, victims' compensation fund. Little online access. Deferred to a later refresh."
	}

	src018: {
		id:          "SRC-018"
		file:        "https://registry.faa.gov/database/ReleasableAircraft.zip"
		format:      "csv"
		origin:      "faa-registry"
		role:        ["evidence", "id_overlay"]
		status:      "active"
		licence:     "US government work (public domain)"
		description: "FAA releasable aircraft database (bulk) — ownership history for Epstein-linked tail numbers; supports flight-log edges. ID overlay is N-numbers on Aircraft entities only. Priority: now."
	}

	src019: {
		id:          "SRC-019"
		file:        "https://www.sec.gov/edgar"
		format:      "json"
		origin:      "sec-edgar"
		role:        ["evidence", "id_overlay"]
		status:      "active"
		licence:     "US government work (public domain)"
		description: "SEC EDGAR — filings for financial organizations already in the graph. Full API. ID overlay is CIKs on organisations only. Priority: later."
	}

	src020: {
		id:          "SRC-020"
		file:        "https://www.muckrock.com/"
		format:      "pdf"
		origin:      "muckrock"
		role:        ["evidence"]
		status:      "active"
		licence:     "FOIA releases are US government works (17 USC 105). MuckRock ToS (Wayback 2026-12-07): limited non-transferable licence, no commercial or derivative use, no data mining or robots; MuckRock-authored metadata not publishable (checked 2026-12-09)"
		description: "MuckRock — FOIA results from the FBI and Bureau of Prisons that never reach vault.fbi.gov. Deferred to a later refresh."
	}

	src021: {
		id:          "SRC-021"
		file:        "https://web.archive.org/cdx/search/cdx"
		format:      "json"
		origin:      "archive-mirrors"
		role:        ["mirror"]
		status:      "active"
		licence:     "copies of SRC-001 (US government work); Internet Archive and DocumentCloud access terms apply"
		description: "Internet Archive (Wayback lookup API) and DocumentCloud mirrors of the DOJ data sets (SRC-001) — fallback copies and a way to diff DOJ replacements or removals. Adds no citations or IDs (ADR-006). Priority: now."
	}

	src022: {
		id:           "SRC-022"
		file:         "https://github.com/rhowardstone/doj-rescan/releases/tag/hashes-2026-09-14"
		format:       "csv"
		origin:       "doj-rescan"
		role:         ["mirror"]
		status:       "active"
		licence:      "none declared (no LICENSE file, checked 2026-12-09). Hashes and scan dates are reproducible facts about public DOJ files; published with attribution (ADR-010)"
		attribution:  "doj-rescan by Rye Howard-Stone (https://github.com/rhowardstone/doj-rescan)"
		record_count: 1393164
		description:  "rhowardstone/doj-rescan SHA-256 manifest of justice.gov Epstein files, release hashes-2026-09-14 (asset doj-rescan-hashes-2026-09-14.csv.gz, 67 MB). 8 columns: efta, dataset, status, content_length, actual_bytes, sha256, content_type, last_modified. 1,393,164 rows, 1,388,257 with a SHA-256, 4,901 HTTP 404 at scan time, 6 other (too large or HTTP 502). Baseline for DOJ change detection (ADR-008, ticket 21). Adds no citations or IDs."
	}

	src023: {
		id:           "SRC-023"
		file:         "https://huggingface.co/datasets/kabasshouse/epstein-data/tree/bd952b385b138bcf2d3405c5eac6baef05c8110b/data/documents"
		format:       "parquet"
		origin:       "kabasshouse-doj-ocr"
		role:         ["extraction"]
		status:       "active"
		licence:      "CC BY 4.0 (LICENSE file at the pinned commit, checked 2026-12-09). DataSet 9 rows are rhowardstone Tesseract text, which may carry CC BY-NC-SA (SRC-004). Internal use; only EFTA IDs (DOJ identifiers) are committed or published (ADR-010, ADR-013)"
		attribution:  "DOJ OCR text from epstein-data by kabasshouse (https://huggingface.co/datasets/kabasshouse/epstein-data), CC BY 4.0. unify-graph records only EFTA IDs found through it."
		extracted_at: "2026-12-09"
		record_count: 1424673
		description:  "Hugging Face dataset kabasshouse/epstein-data, pinned to commit bd952b385b138bcf2d3405c5eac6baef05c8110b. Only the documents layer is used: 15 parquet files (about 0.63 GB), one row per DOJ EFTA file, file_key = EFTA ID. 856k rows are Gemini 2.5 Flash Lite OCR by kabasshouse; 531,279 DataSet 9 rows are Tesseract text imported from rhowardstone. Corroboration only (ADR-013): a candidate's full name in a Gemini, non-photo row gives the doc:doj_ocr extraction, recorded as the smallest EFTA ID. The recovered_redactions layer is never downloaded. Fetched by scripts/doj_ocr_fetch.py into the gitignored .cache/doj-ocr/, sha256-pinned per file."
	}
}
