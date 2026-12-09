# New Primary-Source Releases, 2026-04-25 to 2026-12-09

**Research date:** 2026-12-09
**Purpose:** Ticket `data-refresh-2026-12/02`. Find what changed in each registered source (`.kb/sources.cue`) since the last refresh, and whether SRC-005/006 can be ingested per document.
**Method:** I fetched the official pages directly with curl, `gh api` and Wayback CDX, and used web search only to find leads. Markers: `[VERIFIED]` means I fetched it myself on 2026-12-09. `[INFERRED]` means I concluded it from the cited evidence. `[UNCERTAIN]` means it is unconfirmed. `[NOT_FOUND]` means I searched and found nothing; the places I looked are named.

## Summary

### Changed inside the window

| Source | What changed | Date | Format | API / bulk | Auth | Licence |
|---|---|---|---|---|---|---|
| SRC-002 epsteininvestigation.org | **Retired.** Every `/api/*` path 308s to `/`, and the homepage is a shutdown notice | between 2026-05-27 and 2026-05-29 | none | none | — | — |
| SRC-003 epsteinexposed.com | API **v2** (27 endpoints) plus anonymous CSV exports. Persons rose from 1,480 to 1,850 | v2 docs sample timestamp 2026-02-24; counts as of 2026-12-09 | JSON, CSV, NDJSON (paid) | yes | none for 100 req/h; paid key for more | "Public Interest — Attribution Requested" |
| SRC-004 rhowardstone | **v6** release (re-OCR of 2.9M pages). **Licence changed** from public domain to CC BY-NC-SA 4.0. Git history rewritten | v6 published 2026-11-22; licence switch between 2026-03-20 and 2026-05-29 | SQLite `.db.gz`, JSON, CSV | bulk (GitHub releases) | none | **CC BY-NC-SA 4.0** |
| SRC-005 House Oversight | 16 new interview/deposition transcripts (10 released May–Aug, 6 first linked from the Nov report) plus the majority report. **No new document batches** | 2026-05-13 → 2026-11-10 | text-layer PDF | no API; direct PDF URLs | none | US govt work [INFERRED] |
| SRC-011 CourtListener | Maxwell §2255 (25-cv-10468 / 20-cr-330) briefed and denied | reply due 2026-04-30; denied late Aug 2026 | JSON API, PDFs | API needs a token (401 without one) | token | free/public |

### Before the window but still relevant (no change found in the window)

| Source | State on 2026-12-09 | Last substantive release |
|---|---|---|
| SRC-001 DOJ EFTA library | Data Sets 1–12 plus consolidated "Court Records". The index lists the same 73 links as on 2026-04-25 | DS9–12 on 2026-01-30 |
| SRC-006 Grand jury | SDNY 2019, Maxwell 2020 and the federal FL 05-02/07-103 grand juries were unsealed in Dec 2025 and are hosted in DOJ "Court Records" folders. The FL state 2006 grand jury was released 2024-07-01 | Dec 2025 |

## SRC-001 — DOJ Epstein Library (EFTA data sets)

- **URL:** https://www.justice.gov/epstein/doj-disclosures
- **New data sets in the window:** none [VERIFIED].
  - Today's index lists Data Sets 1–12, then "Court Records", FOIA (CBP/FBI/BOP/Florida), "First Phase of Declassified Epstein Files", "BOP Video Footage", "Maxwell Proffer" and "Memoranda and Correspondence" ([index](https://www.justice.gov/epstein/doj-disclosures)).
  - The set of `/epstein/...` hrefs on the index is identical, 73 = 73, to the Wayback capture of 2026-04-25 ([capture](https://web.archive.org/web/20260425001425/https://www.justice.gov/epstein/doj-disclosures)).
  - **Caveat:** this compares only the index page. Files added to or removed from the paginated per-data-set listings are not covered.
  - Ignore the `Last-Modified` header and the daily churn in Wayback digests; neither is a content-change signal.
- **Removals:** DOJ pulled "several thousand" documents after victims' counsel flagged them in Feb 2026 ([Inquirer, 2026-02-02](https://www.inquirer.com/news/nation-world/epstein-files-victim-identities-justice-department-20260202.html)).
  - NPR reported withheld or removed Trump-related files, with an update dated 2026-08-24 on an Oversight Democrats probe ([OPB/NPR](https://www.opb.org/article/2026/02/24/doj-removed-withheld-epstein-files-related-to-accusations-about-trump/)).
  - rhowardstone keeps a removal audit: `doj_audit/CONFIRMED_REMOVED.csv`, plus `SIZE_MISMATCHES.csv` with 23,989 rows ([README](https://github.com/rhowardstone/Epstein-research-data/blob/main/README.md)).
  - No DOJ-announced additions in the window: `[NOT_FOUND]` (looked at the DOJ index, web search for Jun–Oct 2026 and DOJ OPA).
- **Format and addressing:** one PDF per document, named by EFTA number, at a stable path.
  - Path pattern: `https://www.justice.gov/epstein/files/DataSet%2012/EFTA02730265.pdf` ([DS12 listing](https://www.justice.gov/epstein/doj-disclosures/data-set-12-files)).
  - EFTA→data-set ranges (DS1 `EFTA00000001` … DS12 `EFTA02731783`) are in rhowardstone's [`efta_dataset_mapping.json`](https://github.com/rhowardstone/Epstein-research-data/blob/main/efta_dataset_mapping.json).
- **Bulk access barrier:** every `/epstein/files/...` request first 302s to `/age-verify?destination=...` [VERIFIED for DS4 and DS12 paths].
  - The gate is an age interstitial plus Akamai bot-manager cookies (`_abck`, `bm_sz`).
  - The full-text search page also needs an Akamai `bm-verify` token ([search](https://www.justice.gov/epstein/search)).
  - No official API and no bulk archive. Programmatic ingest has to go through a mirror (DugganUSA, rhowardstone, archive.org).
- **Licence:** US government works ([rhowardstone README §License](https://github.com/rhowardstone/Epstein-research-data/blob/main/README.md)).
- **Entities touched:** every entity. DS9–12 are the bulk.

## SRC-002 — epsteininvestigation.org (retired)

- **Status:** retired [VERIFIED]. The homepage now reads:
  > "The Epstein Document Archive has been retired … It has been wound down as of May 2026. The source documents remain publicly available: U.S. Department of Justice — Epstein Files Release; Jmail — alternative searchable archive."

  ([site](https://www.epsteininvestigation.org/))
- **Shutdown window:** the Wayback capture of 2026-05-27 23:21Z still shows the live archive (207,251 docs, 23,540 names, 3,004 flights). The capture of 2026-05-29 15:49Z shows the retirement notice ([live](https://web.archive.org/web/20260527232120/https://epsteininvestigation.org/), [retired](https://web.archive.org/web/20260529154920/https://epsteininvestigation.org/)).
- **API:** `/api/download/entities` and `/api` both return `HTTP 308 → /` [VERIFIED 2026-12-09]. This matches ticket 01.
- **Where the data went:** no successor dataset and no data dump was announced. `[NOT_FOUND]`; I looked in:
  - the retirement page;
  - GitHub search for `epsteininvestigation`;
  - the GitHub org `Jmail-Archive`, which has 0 public repos ([org](https://github.com/Jmail-Archive)).
- **The notice's pointers:**
  - DOJ, and Jmail at `jmail.ai` (timed out from here). Jmail's known domain is https://jmail.world. It is a Gmail-style viewer by Riley Walz and Luke Igel ([Fast Company](https://www.fastcompany.com/91465154/the-easiest-way-to-search-the-new-epstein-files)).
  - I found no public API or bulk download for Jmail [UNCERTAIN; the homepage is JS-rendered].
- **Archived CSV:** Wayback CDX lists one capture of `epsteininvestigation.org/api/download/entities` (2026-02-15, `text/csv`, 3,870 bytes). Its size suggests a partial or truncated response [UNCERTAIN]. The Internet Archive was "temporarily offline" when I tried to fetch it.
- **Practical substitute:** `https://epsteinexposed.com/api/v2/export/persons` (anonymous CSV, 1,850 rows; see SRC-003).
- **Recommendation for ticket 03:** keep `epstein_archive_ids.cue` frozen as historical provenance, or drop it. This is a policy call, not decided here.

## SRC-003 — epsteinexposed.com

- **URL:** https://epsteinexposed.com/api-docs
- **API:** v2 at base `/api/v2`, 27 REST endpoints, with an OpenAPI spec at [`/api/v2/openapi.json`](https://epsteinexposed.com/api/v2/openapi.json) [VERIFIED].
  - Endpoints include persons (with `/connections`, `/documents`, `/flights`, `/donations`), documents (`/{id}/ocr`, `/{id}/integrity`), emails, flights, organizations, nonprofits, `doj-audit`, `network/graph|path|co-occurrence` and `export`.
  - Withheld documents return HTTP **451**.
- **Auth and rate limits:**

  | Tier | Rate limit | Cost |
  |---|---|---|
  | Anonymous | 100 req/h per IP | free |
  | Researcher | 5,000/h | $29/mo |
  | Journalist | 25,000/h | $99/mo |
  | Enterprise | not captured | $299/mo |

  - Paid tiers use an `X-API-Key: ee_v2_...` header.
  - Docs warn: "Keyless requests from Python's requests library are challenged by our firewall and return 403" ([api-docs](https://epsteinexposed.com/api-docs)).
- **Bulk exports** (`/api/v2/export`) [VERIFIED anonymously]:
  - `persons`: CSV, **1,850** records.
  - `flights`: 3,652.
  - `locations`: 83.
  - `organizations`: 133.
  - `document-persons`: zip, "Journalist tier or higher".
- **v1 still answers:** `/api/v1/persons` returns 200 JSON to curl [VERIFIED]. `scripts/epstein_exposed_sweep.py` still targets v1, but v1 no longer appears in the docs, so it is a deprecation risk. Ticket 01 reports the sweep working (82/135 matched).
- **Terms:** last updated 2026-02-17. The site calls itself "non-commercial, public interest" and forbids scraping "at a rate that degrades site performance" ([terms](https://epsteinexposed.com/terms)). API responses carry `"license": "Public Interest — Attribution Requested"`.
- **Entities touched:** a person index over all DOJ, House and court material, so potentially all 135.

## SRC-004 — rhowardstone/Epstein-research-data

- **URL:** https://github.com/rhowardstone/Epstein-research-data
- **Releases** ([releases](https://github.com/rhowardstone/Epstein-research-data/releases)):
  - **v5.2** (2026-03-23): consolidated DB collection, PII-redacted. Still the only home of `alteration_results`, `redaction_analysis_ds10`, `prosecutorial_query_graph` and the FAISS index.
  - **v6** (2026-11-22): every page re-OCRed with Google Document AI ([v6 notes](https://github.com/rhowardstone/Epstein-research-data/releases/tag/v6)).
    - 2,926,271 pages re-OCRed. `pages.text_content` holds the new OCR and `pages.text_doj` holds DOJ's original layer.
    - New `has_handwriting` flag on 13,148 pages ("approximate, not a census") and `has_ocr_gain` on 71,413 pages.
    - 25 assets, 6.0 GB.
    - The FAISS index is **not** rebuilt.
  - Commit `251ebd7` (2026-11-25) added an md5/sha256 manifest covering 1,457,842 files (~388 GB).
- **Counts. The brief's "1,614 vs 524" compares two different files:**

  | File | Earlier | Now |
  |---|---|---|
  | `persons_registry.json` | 1,614, already in captures of [2026-02-19](https://web.archive.org/web/20260219173204/https://github.com/rhowardstone/Epstein-research-data), 2026-03-01 and 2026-03-20 | 1,614 [VERIFIED] |
  | `knowledge_graph_entities.json` | 524 (Feb 2026 README) | **606** [VERIFIED] |
  | `knowledge_graph_relationships.json` | 2,096 | **2,302** ([README](https://github.com/rhowardstone/Epstein-research-data/blob/main/README.md)) |
  | `knowledge_graph.db` | 524 entities / 2,096 relationships | unchanged (README) |

  - **What actually grew in the window is the curated KG** (+82 entities), not the person registry.
  - The registry is noisier. Its sources, by entry count: `epstein-pipeline` 1,195, `knowledge-graph` 285, `la-rana-chicana` 237, `wikipedia-epstein-list` 45, `bondi-pep-letter-2026` 19, `jmail-world` 9, others ≤2 [VERIFIED]. It also has junk entries such as `"(b) (6)"`.
  - Ticket 01's "registry has grown" and ticket 03's "~1,528 unmatched" pool should be read with that in mind. A pool against the 606-entity KG would be smaller and cleaner.
- **Licence changed** [VERIFIED at both ends]:
  - Captures up to **2026-03-20** (v5.1 era) say: "This structured data is released into the public domain."
  - By the **2026-05-29** capture, and in today's `LICENSE`, it is **CC BY-NC-SA 4.0**, © 2025-2026 Rye Howard-Stone ([LICENSE](https://github.com/rhowardstone/Epstein-research-data/blob/main/LICENSE)).
  - Whether v5.2 (2026-03-23) shipped under the old statement is [UNCERTAIN], because the 2026-03-25 capture is empty.
  - `.kb/sources.cue` still says "public domain v3.0", which is stale.
  - **Open question for ticket 03:** whether NonCommercial/ShareAlike data can feed the graph and site. Not decided here.
- **History rewritten** [INFERRED]: the 2026-05-29 capture shows 53 commits. Today the repo has 3, and the root commit `571d78e` (2026-05-31) adds every file. Old SHAs won't resolve, so commit history is not a usable change log.
- **Entities touched:** all 135. Existing overlay: `rhowardstone_ids.cue`.

## SRC-005 — House Oversight Committee

**New releases in the window:** all are interview or deposition transcripts, plus one report [VERIFIED from each release page]. No new DOJ or estate document batches in the window: `[NOT_FOUND]`. I looked in the oversight.house.gov `?s=epstein` result pages 1–4 and web search for oversightdemocrats.house.gov. Democrats' estate photo batches were Dec 2025 ([CBS](https://www.cbsnews.com/live-updates/epstein-files-photos-house-democrats-estate)).

| Released | Transcript(s) | Interview date | Graph entity |
|---|---|---|---|
| 2026-05-13 | [Waitt](https://oversight.house.gov/wp-content/uploads/2026/05/Waitt-Transcript.pdf), [Lutnick](https://oversight.house.gov/wp-content/uploads/2026/05/Lutnick-Transcript.pdf) ([release](https://oversight.house.gov/release/oversight-committee-releases-waitt-and-lutnick-transcripts/)) | 04-30, 05-06 | — (Ted Waitt **not in graph**), `howard_lutnick` |
| 2026-06-04 | [Tova Noel](https://oversight.house.gov/wp-content/uploads/2026/06/Tova-Noel-Transcript.pdf), [Bondi](https://oversight.house.gov/wp-content/uploads/2026/06/Final-Bondi-Transcript.pdf) ([release](https://oversight.house.gov/release/oversight-committee-releases-additional-epstein-investigation-transcripts/)) | 05-18, 05-29 | — (Noel **not in graph**), `pam_bondi` |
| 2026-06-23 | [Gates](https://oversight.house.gov/wp-content/uploads/2026/06/Bill-Gates-Transcript.pdf), [Groff](https://oversight.house.gov/wp-content/uploads/2026/06/Lesley-Groff-Transcript.pdf) ([release](https://oversight.house.gov/release/oversight-committee-releases-gates-and-groff-transcripts/)) | 06-10, 06-09 | `bill_gates`, `lesley_groff` |
| 2026-07-17 | [Leon Black](https://oversight.house.gov/wp-content/uploads/2026/07/Leon-Black-Final-Transcript-7.16.26.pdf), [Doug Band](https://oversight.house.gov/wp-content/uploads/2026/07/Band-Final-Transcript-7.16.26.pdf) ([release](https://oversight.house.gov/release/oversight-committee-releases-leon-black-and-doug-band-transcripts/)) | 06-26, 06-30 | `leon_black`, — (Band **not in graph**) |
| 2026-07-29 | [Ruemmler](https://oversight.house.gov/wp-content/uploads/2026/07/Ruemmler-Final-Transcript_Redact-7.28.26.pdf) ([release](https://oversight.house.gov/release/oversight-committee-releases-kathryn-ruemmler-transcript/)) | 07-15 | `kathryn_ruemmler` |
| 2026-08-26 | [Jes Staley](https://oversight.house.gov/wp-content/uploads/2026/08/Jes-Staley-Final-Transcript_Redacted-8.26.26.pdf) ([release](https://oversight.house.gov/release/oversight-committee-releases-jes-staley-transcript/)) | 07-24 | `jes_staley` |
| 2026-11-10 | [Majority report](https://oversight.house.gov/wp-content/uploads/2026/11/A-Review-of-the-Federal-Governments-Mishandling-of-the-Jeffrey-Epstein-and-Ghislaine-Maxwell-Criminal-Investigations_OGR-Maj-Report.pdf) ([release](https://oversight.house.gov/release/house-oversight-committee-releases-report-on-the-federal-governments-mishandling-of-epstein-and-maxwell-criminal-investigations/)), plus transcripts first linked there: [Maxwell](https://oversight.house.gov/wp-content/uploads/2026/11/Maxwell-Final-Transcript.pdf), [Wexner](https://oversight.house.gov/wp-content/uploads/2026/11/Wexner-Final-Transcript.pdf), [H. Clinton](https://oversight.house.gov/wp-content/uploads/2026/11/HRC-Final-Transcript.pdf), [W. J. Clinton](https://oversight.house.gov/wp-content/uploads/2026/11/WJC-Final-Transcript.pdf), [Kahn](https://oversight.house.gov/wp-content/uploads/2026/11/Kahn-Final-Transcript.pdf), [Indyke](https://oversight.house.gov/wp-content/uploads/2026/11/Indyke-Final-Transcript.pdf) | upload month 2026-11 from URL path [INFERRED]; interview dates not captured | `maxwell`, `wexner`, — (Hillary Clinton **not in graph**), `bill_clinton`, `richard_kahn`, `darren_indyke` |

- The report page also re-links older transcripts:
  - [Barr](https://oversight.house.gov/wp-content/uploads/2025/09/Barr-Transcript.pdf) (2025-09) → `bill_barr`.
  - [Acosta](https://www.dropbox.com/scl/fi/amc04yr68a1z3ei7hyam3/Acosta-Transcript.pdf?rlkey=cos17ny9t456dugkht352gqju&e=1&dl=0) (Dropbox) → `acosta`.
  - [Sarah Kellen](https://drive.google.com/file/d/1nPDWYcqxugpod1-b98xuayS-RkUtrcyS/view) (Google Drive) → `sarah_kellen`.
- The report draws on financial records subpoenaed from J.P. Morgan and Deutsche Bank ([subpoena release, 2025-11-18](https://oversight.house.gov/release/chairman-comer-subpoenas-banks-for-epstein-records-seeks-information-from-usvi-attorney-general/)). Those institutions sit in `financial_institutions.cue`, not in people/organizations.
- **Earlier document batches** (pre-window, still unintegrated):
  - DOJ records, 33,295 pages, 2025-09-02 ([release](https://oversight.house.gov/release/oversight-committee-releases-epstein-records-provided-by-the-department-of-justice/), [Drive](https://drive.google.com/drive/folders/1TrGxDGQLDLZu1vvvZDBAh-e7wN3y6Hoz)).
  - Estate records, 2025-09-08 ([release](https://oversight.house.gov/release/oversight-committee-releases-records-provided-by-the-epstein-estate-chairman-comer-provides-statement/)).
  - Estate records, 20,000 pages, 2025-11-12 ([release](https://oversight.house.gov/release/oversight-committee-releases-additional-epstein-estate-documents/), [Drive](https://drive.google.com/drive/folders/1hTNH5woIRio578onLGElkTWofUSWRoH_)).
  - Each batch has a Dropbox backup.

### Addressability (SRC-005)

- **Transcripts and report:** one PDF each, at stable `oversight.house.gov/wp-content/uploads/YYYY/MM/<name>.pdf` URLs. They have no Bates numbers.
  - They are **text-native, not scans** [VERIFIED]. `pypdf` extracts clean text from the Staley PDF: 200 pages, with line-numbered Q&A and a list of who attended.
  - Names are searchable with ordinary text extraction. There is no name index.
- **Estate batches:** Bates-stamped **`HOUSE_OVERSIGHT_nnnnnn`**, laid out as an e-discovery production.
  - Folders `HOUSE_OVERSIGHT_009\TEXT\001\HOUSE_OVERSIGHT_010477.txt` etc.
  - A load-file CSV with columns `Bates Begin/End, Custodian/Source, Date Created, Email From/To/CC/BCC, Email Subject, Original Filename, MD5 Hash, Text Link, Native Link`.
  - This is per-document metadata, including email participants, but it is **not a name index**.
  - **Source:** a third-party gist that reproduces `HOUSE_OVERSIGHT_009.csv` ([gist](https://gist.github.com/segyges/aff315da48c09c779f6a754a3b18c57b), 2025-11-13). It reports per-document OCR `.txt` files alongside the images. I did not open the official Drive folder (it needs a JS client), so the claim that the official folder has the same structure is [UNCERTAIN].
  - A derived plain-text set exists on Hugging Face ([kepom/epstein-files-20k](https://huggingface.co/datasets/kepom/epstein-files-20k)); it is third-party.
  - Per-document URLs are Google Drive file IDs, not stable on Bates.
- **API:** none. Hosting is Google Drive and Dropbox, with no auth.

## SRC-006 — Unsealed grand jury transcripts

**No new grand jury release in the window.** All three federal unsealings were ordered in Dec 2025 under the Epstein Files Transparency Act [VERIFIED from news; orders linked].

| Grand jury | Unsealing | Where hosted now |
|---|---|---|
| SDNY 2019 (Epstein, 19-cr-490, Judge Berman) | granted Dec 2025. About 70 pages: one FBI-agent witness, plus a PowerPoint and call log ([PBS](https://www.pbs.org/newshour/politics/judge-says-justice-department-can-unseal-records-from-epsteins-2019-sex-trafficking-case)) | DOJ ["Court Records › United States v. Epstein, 1:19-cr-00490"](https://www.justice.gov/epstein/doj-disclosures/court-records-united-states-v-epstein-no-119-cr-00490-sdny-2019) (2 listing pages of EFTA PDFs, `EFTA028241xx…`) |
| Maxwell 2020 (20-cr-330, Judge Engelmayer) | granted 2025-12-09 ([opinion](https://nysd.uscourts.gov/sites/default/files/2025-12/PAE%20Maxwell%20Opinion%202025.12.09%20%28As%20Docketed%29.pdf)) | DOJ ["Court Records › United States v. Maxwell, 1:20-cr-00330"](https://www.justice.gov/epstein/doj-disclosures/court-records-united-states-v-maxwell-no-120-cr-00330-sdny-2020) (9+ listing pages, `EFTA028293xx…`) |
| FL federal 2005/2007 (In re Grand Jury 05-02 & 07-103, 9:25-mc-80920, Judge Smith) | granted 2025-12-05 ([CBS](https://www.cbsnews.com/amp/news/jeffrey-epstein-grand-jury-transcripts-unsealed-florida)) | DOJ ["Court Records › In re Grand Jury 05-02 & 07-103"](https://www.justice.gov/epstein/doj-disclosures/court-records-re-grand-jury-05-02-wpb-07-103-wpb-no-925-mc-80920-sd-fla-2025): 4 PDFs, `EFTA02819479/485/488/502`. Docket on [CourtListener RECAP](https://storage.courtlistener.com/recap/gov.uscourts.flsd.693993/gov.uscourts.flsd.693993.8.0.pdf) |
| FL **state** 2006 (Palm Beach) — *not in the SRC-006 description; extra* | released 2024-07-01 under amended Fla. Stat. 905.27 ([PBS](https://www.pbs.org/newshour/nation/newly-released-epstein-transcript-florida-prosecutors-knew-billionaire-raped-teen-girls-years-before-cutting-deal)) | [DocumentCloud](https://s3.documentcloud.org/documents/24785612/epstein-transcripts.pdf); also DOJ ["Court Records › CA Florida Holdings v. Aronberg"](https://www.justice.gov/epstein/doj-disclosures/court-records-ca-florida-holdings-llc-publisher-palm-beach-post-v-aronberg-no-50-2019-ca-014681-xxxx-mb) |

- The registry's "FL 2005/2007" maps to the **federal** 05-02/07-103 grand juries. The 2006 state grand jury is a separate record.
- The DOJ "Court Records" folder note says it "contains previously released files from the former Court Records page … consolidated here", and that grand jury material carries Rule 6(e) redactions ([index](https://www.justice.gov/epstein/doj-disclosures)). That structure was already there on 2026-04-25.
- **Which EFTA files inside the 19-cr-490 and 20-cr-330 folders are the transcripts** is [UNCERTAIN].
  - The folders mix docket filings with grand jury material. Listings show bare `EFTAnnnnnnnn.pdf` names with no titles.
  - Third-party OCR suggests the SDNY 2019 testimony also appears in DS6 (`EFTA00008529`–`EFTA00008585`, "testified before this grand jury on June 18th, 2019") ([epsteinexposed EFTA00008585](https://epsteinexposed.com/documents/efta-efta00008585)). Unverified against DOJ because of the age gate.

### Addressability (SRC-006)

- **Individually addressable:** yes, by EFTA number at stable DOJ paths, e.g.
  `/epstein/files/Court%20Records/In%20re%20Grand%20Jury%2005-02%20(WPB)%20%26%2007-103%20(WPB)%2C%20No.%20925-mc-80920%20(S.D.%20Fla.%202025)/EFTA02819479.pdf` [VERIFIED as listed]. Fetching it hits the same age-verify/Akamai gate as SRC-001.
- **No Bates number beyond the EFTA ID.**
- **No machine-readable name index** from DOJ or the courts: `[NOT_FOUND]` (DOJ library pages, court orders).
- **Text:**
  - DOJ PDFs carry DOJ's own text layer; rhowardstone v6 shows it is often poor (`text_doj` vs the re-OCRed `text_content`). Searchable text is most practical through rhowardstone v6 `full_text_corpus.db` (FTS) or epsteinexposed `/api/v2/documents/{id}/ocr`.
  - The 2024 state transcript on DocumentCloud has DocumentCloud's OCR [INFERRED].
- **Entities likely touched:** `epstein`, `maxwell`, `acosta` (NPA era), `virginia_giuffre`, `sarah_kellen`, `nadia_marcinkova`, `adriana_ross`, `lesley_groff`. Testimony is mostly law-enforcement hearsay ([PBS](https://www.pbs.org/newshour/nation/grand-juries-that-indicted-epstein-and-maxwell-did-not-hear-directly-from-victims-justice-department-tells-judge)), so expect few new names.

## SRC-011 — CourtListener

- **New filings in the window:**
  - Maxwell's pro se §2255 motion, filed 2025-12-17 in 20-cr-330 / **25-cv-10468** (SDNY). The government's response was due 2026-03-31 and Maxwell's reply 2026-04-30.
  - Amendments were allowed in Feb 2026 after the DOJ release.
  - **Denied** by Judge Engelmayer as "demonstrably meritless" in late Aug 2026 ([Al Jazeera, 2026-08-25](https://www.aljazeera.com/news/2026/8/25/us-judge-denies-ghislaine-maxwells-frivolous-bid-to-throw-out-conviction); [PBS](https://pbs.org/newshour/nation/federal-judge-rejects-ghislaine-maxwells-miscarriage-of-justice-claim-and-bid-for-prison-release)).
  - The exact order date and any Second Circuit appeal are [UNCERTAIN].
  - RECAP copies of filings are on public storage, e.g. [gov.uscourts.nysd.539612.869.0.pdf](https://storage.courtlistener.com/recap/gov.uscourts.nysd.539612/gov.uscourts.nysd.539612.869.0.pdf) (539612 = 20-cr-330).
- **Grand jury unsealing dockets:** 9:25-mc-80920 (S.D. Fla., RECAP docket `flsd.693993`). The SDNY unsealing motions were in 19-cr-490 and 20-cr-330. All are pre-window.
- **API availability** [VERIFIED]:
  - `GET /api/rest/v4/search/?q=Epstein&type=r…` returns **401 "Authentication credentials were not provided."** without a token.
  - Docket HTML pages return 403 to curl.
  - The docs say "many of our APIs are open by default" and recommend token auth ([v4 overview](https://wiki.free.law/c/courtlistener/help/api/rest/v4/overview)). The quoted authenticated limits (5/min, 50/h, 125/day) came from a summarizer and are [UNCERTAIN].
  - No CourtListener token in the environment or repo. The human needs to supply one, from the password manager, before ticket 01/05 can re-sweep.
- **Licence:** free/public court records. The entities and opinions are already in `courtlistener_ids.cue`.
- **Entities touched:** `maxwell`, `epstein`, `laura_menninger` (counsel), `virginia_giuffre`.

## Entity impact

New-in-window material by entity in people/organizations:

| Entity key | New source(s) in window |
|---|---|
| `maxwell` | Oversight deposition transcript (Nov), §2255 denial (Aug) |
| `jes_staley` | Oversight transcript (Aug) |
| `leon_black` | Oversight transcript (Jul); `apollo` context |
| `bill_gates` | Oversight transcript (Jun) |
| `lesley_groff` | Oversight transcript (Jun) |
| `howard_lutnick` | Oversight transcript (May) |
| `pam_bondi` | Oversight transcript (Jun) |
| `kathryn_ruemmler` | Oversight transcript (Jul) |
| `wexner` | Oversight transcript (Nov); `l_brands`, `victoria_secret` context |
| `bill_clinton` | Oversight transcript (Nov) |
| `darren_indyke`, `richard_kahn` | Oversight transcripts (Nov); estate entities `southern_trust`, `financial_trust`, `gratitude_america`, `butterfly_trust` likely discussed [UNCERTAIN] |
| `acosta`, `bill_barr`, `sarah_kellen` | transcripts re-linked in the Nov report (pre-window interviews) |
| all | rhowardstone v6 re-OCR (better text for name search); KG 524 → 606 |

**Candidate new entities** (transcribed witnesses not in the graph): Ted Waitt, Doug Band, Hillary Clinton, Tova Noel. JPMorgan Chase and Deutsche Bank (Oversight bank subpoenas) are in `financial_institutions.cue`.

## Corrections for `.kb/sources.cue`

- **SRC-002:** mark dead since ~2026-05-28 and point to the retirement notice.
- **SRC-003:** v2 API. Anonymous 100/h. Persons 1,850. Exports are anonymous except `document-persons`.
- **SRC-004:** licence **CC BY-NC-SA 4.0** (not public domain). Latest release v6 (2026-11-22). KG 606 entities / 2,302 relationships. persons_registry 1,614 (unchanged since Feb).
- **SRC-005:** add the 2026 transcript PDFs. Note the estate Bates scheme `HOUSE_OVERSIGHT_nnnnnn`.
- **SRC-006:** `file` should point at the DOJ Court Records folders. Distinguish the federal FL GJ (9:25-mc-80920) from the FL state 2006 GJ.
- **SRC-011:** the v4 API needs a token.
