# Epstein Primary-Source Releases, 2026-04-25 to 2026-12-09

**Research Date:** 2026-12-09
**Purpose:** Find out which first-party Epstein sources were released or changed after the last enrichment (`1aab8dc`, 2026-04-25). For each one, record the URL, format, API or bulk access, and the entities in `people.cue` / `organizations.cue` it touches. This feeds ticket `data-refresh-2026-12/02` and the intake-policy decision in `03`.

Confidence markers:

- `[VERIFIED]`: seen in the primary source, an index, or an HTTP response during this research.
- `[INFERRED]`: concluded from stated evidence.
- `[UNCERTAIN]`: not confirmed.
- `[NOT_FOUND]`: searched the listed locations and found nothing.

For the "entities touched" columns:

- `[VERIFIED]` means the entity's full name or a known alias, such as "JPMorgan"/"JPMC" or "Prince Andrew", occurs in the downloaded text. It can also mean the witness is named in the release title.
- `[INFERRED]` means the match comes from secondary reporting or from the role of the case.
- Entity keys are the ones in `people.cue` / `organizations.cue` and related files (135 entities).

---

## Summary table

| # | Source | Date(s) in window | URL | Format | API / bulk | Entities touched |
|---|--------|-------------------|-----|--------|-----------|------------------|
| 1 | DOJ Epstein Library (EFTA data sets 1–12, Court Records, FOIA) | **No new data set.** The index is unchanged between 2026-04-24 and 2026-12-09 | https://www.justice.gov/epstein/doj-disclosures | PDF per EFTA ID (plus video and audio) | No API. Per-file URL template `…/epstein/files/DataSet%20N/EFTA########.pdf`. Per-set ZIPs sit behind an age gate | All (corpus-wide) |
| 2 | House Oversight (majority): transcribed-interview transcripts | 2026-05-13, 06-04, 06-23, 07-17, 07-29, 08-26, plus a batch of "final" transcripts uploaded 2026-11-09 | https://oversight.house.gov/release/ (see §2) | PDF (text layer). One transcript is on Google Drive | No API. The WP REST API returns 401. Sitemaps are usable for discovery | howard_lutnick, pam_bondi, bill_gates, lesley_groff, leon_black, kathryn_ruemmler, jes_staley, sarah_kellen, darren_indyke, richard_kahn, maxwell, wexner, bill_clinton [VERIFIED] |
| 3 | House Oversight majority staff report "A Review of the Federal Government's Mishandling…" | 2026-11-10 (PDF modified 2026-11-09) | https://oversight.house.gov/wp-content/uploads/2026/11/A-Review-of-the-Federal-Governments-Mishandling-of-the-Jeffrey-Epstein-and-Ghislaine-Maxwell-Criminal-Investigations_OGR-Maj-Report.pdf | PDF, 137 pp., 1.8 MB | None | ~45 entities [VERIFIED], see §3 |
| 4 | House Oversight: Leon Black subpoenas, contempt, NDA fight | 2026-06-26, 09-03, 09-11, 09-15 | §2 links | HTML press releases | None | leon_black [VERIFIED] |
| 5 | Grand jury: SDNY / S.D. Fla. federal | Nothing new posted in window. Preska order of 2026-08-11 authorises DOJ to produce BSF grand-jury-subpoena material | §5 | PDF on DOJ Court Records pages | As for #1 | maxwell, virginia_giuffre, epstein [VERIFIED] |
| 6 | Palm Beach County Clerk: 2006 state grand jury records | [NOT_FOUND] nothing in window | https://www.mypalmbeachclerk.com/ (403 to automated clients) | PDF and audio (2024 release) | None found | epstein, acosta [INFERRED] |
| 7 | CourtListener / RECAP dockets | Active: US v. Maxwell, Giuffre v. Maxwell, Doe v. JPMorgan, plus several **new 2026 cases** (§7) | https://www.courtlistener.com/ | PDF with OCR text | REST v4 needs a token (none found in env, repo, or ~/.config). The Atom search feed and `storage.courtlistener.com` PDFs work without a token | see §7 |
| 8 | Doe v. United States, 9:08-cv-80736 (CVRA) | [NOT_FOUND] no RECAP entries since Dkt 479 (2020-01-10) | https://www.courtlistener.com/docket/4502088/doe-v-united-states/ | PDF | As for #7 | acosta, epstein [INFERRED] |
| 9 | Senate Finance (Wyden): "Looking the Other Way" bank report | 2026-08-04, plus a 2026-06-04 Leon Black referral | https://www.finance.senate.gov/imo/media/doc/wyden_wall_street_epstein_report.pdf | PDF, 67 pp. | None. The site returns 403 to automated clients; Wayback copy used | jp_morgan, deutsche_bank, bank_of_america, leon_black, jes_staley, darren_indyke, richard_kahn, … [VERIFIED] |
| 10 | Congress: Epstein Files Transparency Act II | House 2026-12-01, Senate 2026-12-02 (secondary); not yet signed | https://www.govinfo.gov/content/pkg/BILLS-119hr9694ih/html/BILLS-119hr9694ih.htm | Bill text | govinfo BILLSTATUS XML | — |
| 11 | FAA aircraft registry | Updated daily | https://registry.faa.gov/database/ReleasableAircraft.zip | ZIP of CSV `.txt` | Bulk ZIP, refreshed daily at 23:30 CT | lolita_express (N908JE) [VERIFIED] |
| 12 | Internet Archive / DocumentCloud mirrors of DOJ sets | Wayback captures continue. User-uploaded IA items Feb–Aug 2026 | https://web.archive.org/cdx/search/cdx , https://archive.org/advancedsearch.php | ZIP, PDF | Wayback CDX API, IA advancedsearch. DocumentCloud API [UNCERTAIN] (Cloudflare 403) | — |
| 13 | rhowardstone/Epstein-research-data (derived, not first-party) | v6 release 2026-11-22. History rewrite 2026-05-31. Checksum manifest 2026-11-25 | https://github.com/rhowardstone/Epstein-research-data | SQLite `.db.gz`, JSON, CSV | GitHub releases and raw files | 82 already mapped. The registry now has **1,614** persons |
| 14 | rhowardstone/doj-rescan (hash manifest of justice.gov) | 2026-09-14 | https://github.com/rhowardstone/doj-rescan/releases/tag/hashes-2026-09-14 | CSV.gz (1,393,164 rows) | GitHub release asset | — |
| 15 | epsteininvestigation.org | **Retired May 2026** (between 05-27 and 05-29) | https://www.epsteininvestigation.org/ | — | Gone. Last copies only in Wayback | see §15 |

---

## 1. DOJ Epstein Library (EFTA data sets)

- [VERIFIED] The index at https://www.justice.gov/epstein/doj-disclosures (fetched 2026-12-09) lists **Data Sets 1–12** and the consolidated "Court Records", "FOIA" and "Prior DOJ Disclosures" sections. The most recent "Related Documentation" items are the letters to Congress of 2025-12-19, 2026-01-30 and 2026-02-14, plus the 3.5M-page [press release](https://www.justice.gov/opa/pr/department-justice-publishes-35-million-responsive-pages-compliance-epstein-files).
- [VERIFIED] The **index did not change in the window.** I compared the links in the Wayback capture `20260424000543` (https://web.archive.org/web/20260424000543/https://www.justice.gov/epstein/doj-disclosures) against the live page. The only differences were share-button URL encodings. Both versions have three "Letter to Congress" links and no "Data Set 13".
- The page's `Last-Modified: 2026-12-08` header and the daily-changing Wayback digests reflect CMS cache churn, not content changes. [INFERRED]
- [VERIFIED] `…/data-set-13-files` and `…/data-set-14-files` return 403, the same body the site serves to bots. Together with the unchanged index, this supports **no Data Set 13**. [INFERRED]
- [VERIFIED] Sampled files carry DOJ `Last-Modified` stamps from 2026-01-30/31, for example [DS12 EFTA02730265](https://www.justice.gov/epstein/files/DataSet%2012/EFTA02730265.pdf) at `Sat, 31 Jan 2026 02:43:48 GMT`.
- The doj-rescan manifest (§14) reports 1,269,621 files stamped 30 Jan 2026, "with later clusters in February and March 2026", and **4,901 HTTP 404s** at scan time. That points to removals and replacements before the window, not new sets. [VERIFIED, from that manifest's release notes]
- [VERIFIED] The Court Records pages assign EFTA IDs above DS12's range, which ends at EFTA02731783. Examples:
  - [US v. Maxwell](https://www.justice.gov/epstein/doj-disclosures/court-records-united-states-v-maxwell-no-120-cr-00330-sdny-2020) → EFTA02829305…
  - [US v. Epstein](https://www.justice.gov/epstein/doj-disclosures/court-records-united-states-v-epstein-no-119-cr-00490-sdny-2019) → EFTA02824136…
  - [In re Grand Jury 05-02 & 07-103](https://www.justice.gov/epstein/doj-disclosures/court-records-re-grand-jury-05-02-wpb-07-103-wpb-no-925-mc-80920-sd-fla-2025) → EFTA02819479, …485, …488, …502 (plus one more)
- **Format:** one PDF per EFTA ID, at `https://www.justice.gov/epstein/files/DataSet%20{N}/EFTA{8 digits}.pdf` or `…/files/Court%20Records/{case title}/EFTA….pdf`. Listing pages paginate 50 per page (`?page=N`).
- **Bulk:**
  - `…/files/DataSet%20{N}.zip` exists, but a direct request 302s to `/age-verify`. I did not bypass the gate.
  - [VERIFIED] Wayback holds `DataSet 12.zip` (captured 2026-01-31, 119,646,283 bytes).
  - **API:** none. `/multimedia-search` returns "Access Denied".
- **EFTA ID → data set ranges:** [VERIFIED] see `efta_dataset_mapping.csv` in rhowardstone/Epstein-research-data (DS1 EFTA00000001 to DS12 EFTA02731783).
- **Un-redactions in window:** Phang v. Blanche (§7) ordered DOJ to unredact or justify specific items: eight emails, two documents with co-conspirator names, FD-302 underlying notes, foreign-language records, and a redaction log. I found **no new postings** on the DOJ index after those orders. [NOT_FOUND] Searched the DOJ index, its April snapshot, and the DS12 listing. DOJ has appealed (D.C. Cir. 26-5299 / 26-5334 / 26-5389). [VERIFIED, CourtListener feed]

## 2. House Oversight Committee: transcripts and Leon Black

Sources: [release-sitemap4.xml](https://oversight.house.gov/release-sitemap4.xml) (lastmod ≥ 2026-04-25) and each release page's `datePublished`.

| Published | Release | Documents | Entities [VERIFIED] |
|-----------|---------|-----------|------------------|
| 2026-05-13 | [Waitt & Lutnick transcripts](https://oversight.house.gov/release/oversight-committee-releases-waitt-and-lutnick-transcripts/) (interviews 04-30, 05-06) | [Lutnick](https://oversight.house.gov/wp-content/uploads/2026/05/Lutnick-Transcript.pdf), [Waitt](https://oversight.house.gov/wp-content/uploads/2026/05/Waitt-Transcript.pdf) | howard_lutnick (Waitt: not in graph) |
| 2026-06-04 | [Kellen transcript + letter to DOJ](https://oversight.house.gov/release/chairman-comer-and-republican-lawmakers-seek-doj-investigation-into-sexual-assault-allegations-made-during-epstein-investigation/) (interview 05-21) | [letter PDF](https://oversight.house.gov/wp-content/uploads/2026/06/Letter-to-DOJ-06.04.2026.pdf); transcript on [Google Drive](https://drive.google.com/file/d/1nPDWYcqxugpod1-b98xuayS-RkUtrcyS/view) | sarah_kellen. The release reports allegations against two men not in the graph and refers them to DOJ. They are allegations only. |
| 2026-06-04 | [Noel & Bondi transcripts](https://oversight.house.gov/release/oversight-committee-releases-additional-epstein-investigation-transcripts/) (05-18, 05-29) | [Bondi](https://oversight.house.gov/wp-content/uploads/2026/06/Final-Bondi-Transcript.pdf), [Noel](https://oversight.house.gov/wp-content/uploads/2026/06/Tova-Noel-Transcript.pdf) | pam_bondi; mcc_manhattan [INFERRED] (Noel was the MCC guard) |
| 2026-06-23 | [Gates & Groff transcripts](https://oversight.house.gov/release/oversight-committee-releases-gates-and-groff-transcripts/) (06-10, 06-09) | [Gates](https://oversight.house.gov/wp-content/uploads/2026/06/Bill-Gates-Transcript.pdf), [Groff](https://oversight.house.gov/wp-content/uploads/2026/06/Lesley-Groff-Transcript.pdf) | bill_gates, lesley_groff |
| 2026-06-26 | [Two subpoenas to Leon Black](https://oversight.house.gov/release/chairman-comer-issues-two-subpoenas-to-leon-black/) | — | leon_black |
| 2026-07-17 | [Black & Band transcripts](https://oversight.house.gov/release/oversight-committee-releases-leon-black-and-doug-band-transcripts/) (06-26, 06-30) | [Black](https://oversight.house.gov/wp-content/uploads/2026/07/Leon-Black-Final-Transcript-7.16.26.pdf), [Band](https://oversight.house.gov/wp-content/uploads/2026/07/Band-Final-Transcript-7.16.26.pdf) | leon_black (Band: not in graph) |
| 2026-07-29 | [Ruemmler transcript](https://oversight.house.gov/release/oversight-committee-releases-kathryn-ruemmler-transcript/) (07-15) | [PDF](https://oversight.house.gov/wp-content/uploads/2026/07/Ruemmler-Final-Transcript_Redact-7.28.26.pdf) | kathryn_ruemmler |
| 2026-08-26 | [Staley transcript](https://oversight.house.gov/release/oversight-committee-releases-jes-staley-transcript/) (07-24) | [PDF](https://oversight.house.gov/wp-content/uploads/2026/08/Jes-Staley-Final-Transcript_Redacted-8.26.26.pdf) | jes_staley |
| 2026-09-03 | [Black did not appear; filed suit](https://oversight.house.gov/release/chairman-comer-issues-statement-on-leon-black-not-appearing-for-deposition/) | — | leon_black |
| 2026-09-15 | [Committee votes to hold Black in contempt](https://oversight.house.gov/release/oversight-committee-republicans-and-democrats-hold-leon-black-in-contempt-for-defying-lawful-subpoenas/) | [TI request](https://oversight.house.gov/wp-content/uploads/2026/03/03.3.2026-Leon-Black-TI-Request.pdf) | leon_black |
| 2026-09-16 | [Survivor's Voice Protection Act (H.R. 10389)](https://oversight.house.gov/release/chairman-comer-introduces-the-survivors-voice-protection-act/) | [bill PDF](https://oversight.house.gov/wp-content/uploads/2026/09/COMER_109_xml.pdf) | — |
| 2026-11-09/10 | "Final" transcripts released with the report (§3) | [Maxwell](https://oversight.house.gov/wp-content/uploads/2026/11/Maxwell-Final-Transcript.pdf), [Wexner](https://oversight.house.gov/wp-content/uploads/2026/11/Wexner-Final-Transcript.pdf), [Indyke](https://oversight.house.gov/wp-content/uploads/2026/11/Indyke-Final-Transcript.pdf), [Kahn](https://oversight.house.gov/wp-content/uploads/2026/11/Kahn-Final-Transcript.pdf), [WJC](https://oversight.house.gov/wp-content/uploads/2026/11/WJC-Final-Transcript.pdf), [HRC](https://oversight.house.gov/wp-content/uploads/2026/11/HRC-Final-Transcript.pdf), [Black empty chair](https://oversight.house.gov/wp-content/uploads/2026/11/Black-Empty-Chair-Final-Transcript.pdf) | maxwell, wexner, darren_indyke, richard_kahn, bill_clinton, leon_black |

- [VERIFIED] The PDF `Last-Modified` for the November batch is 2026-11-09 ~22:05 GMT. The interviews themselves may predate the window; these are the "final" versions.
- [VERIFIED] The Oversight WP REST API returns `401 "Only authenticated users can access the REST API"`. The sitemaps and `/release/feed/` RSS work.
- [NOT_FOUND] No new estate, birthday-book, or bank-record document dumps appeared on oversight.house.gov in the window. Searched release, letter, page, landing and attachment sitemaps for `epstein|estate|birthday|bank|jpmorgan|deutsche` with lastmod ≥ 2026-04-25.
- [NOT_FOUND] Committee Democrats: the press-release list at oversightdemocrats.house.gov is JS-rendered and its RSS returns 410. A web search found only 2025 estate-photo releases.
- Related litigation is on CourtListener and should not be merged with the Oversight entries [VERIFIED]:
  - Black v. House Committee on Oversight, D.D.C. 1:26-cv-03084-CKK (filed 2026-09-03): https://www.courtlistener.com/docket/74743039/black-v-house-committee-on-oversight-and-government-reform/
  - Black v. Garcia (filed 2026-11-04): https://www.courtlistener.com/docket/75072184/black-v-garcia/

## 3. House Oversight majority staff report (2026-11-10)

- [VERIFIED] [Release](https://oversight.house.gov/release/house-oversight-committee-releases-report-on-the-federal-governments-mishandling-of-epstein-and-maxwell-criminal-investigations/) and [PDF](https://oversight.house.gov/wp-content/uploads/2026/11/A-Review-of-the-Federal-Governments-Mishandling-of-the-Jeffrey-Epstein-and-Ghislaine-Maxwell-Criminal-Investigations_OGR-Maj-Report.pdf): 137 pages. The report draws on 19 transcribed interviews and depositions plus DOJ and estate documents.
- [VERIFIED] It cites **71 EFTA IDs** and Bates such as `HOUSE_OVERSIGHT_000400`. That makes it a cross-reference index into the DOJ corpus.
- **Entities named [VERIFIED]** (full name in the text):

  epstein, maxwell, jes_staley, prince_andrew, lesley_groff, trump, leon_black, dershowitz, mark_epstein, acosta, bill_clinton, wexner, robert_maxwell, brunel, martin_nowak, boris_nikolic, bill_gates, lawrence_krauss, glenn_dubin, jeff_bezos, ehud_barak, seth_lloyd, woody_allen, sarah_ferguson, virginia_giuffre, joichi_ito, sarah_kellen, howard_lutnick, brett_ratner, kathryn_ruemmler, leon_botstein, darren_indyke, richard_kahn, pam_bondi, southern_trust, gratitude_america, butterfly_trust, highbridge_capital, harvard_university, dechert_llp, apollo, mc2_agency, cantor_fitzgerald, l_brands, clinton_foundation, deutsche_bank, jp_morgan ("JPMorgan"), barclays, mar_a_lago, mcc_manhattan.

## 4. House Oversight: Leon Black subpoenas and contempt

Covered in the §2 table (rows 2026-06-26 through 2026-09-15) and the related D.D.C. suits listed under it.

## 5. Grand jury transcripts (federal)

- **S.D. Fla. 2005/2007 (In re Grand Jury 05-02 & 07-103, 9:25-mc-80920):**
  - [VERIFIED] The unsealing order is dated 2025-12-05 (Dkt 8, [CourtListener](https://www.courtlistener.com/docket/70892755/8/in-re-grand-jury-05-02-wpb-07-103-wpb/)). This is before the window.
  - [VERIFIED] RECAP has no entries after it.
  - The material is on the DOJ Court Records page (EFTA0281947x–0281950x, see §1).
- **SDNY Epstein 2019 (19-cr-490) and Maxwell 2020 (20-cr-330):**
  - [VERIFIED] Judge Berman's EFTA-based Decision & Order in 19 Cr. 490 appears as an exhibit in New Mexico v. DOJ (Dkt 8-4, 2026-10-12). It predates the window.
  - DOJ hosts both cases' records on Court Records pages with EFTA IDs.
  - [UNCERTAIN] I did not confirm which EFTA files there are grand-jury transcripts. The pages list files only by EFTA number.
- **New in window, Giuffre v. Maxwell, Dkt 1367 (2026-08-11, Preska):**
  - [VERIFIED] It grants the Government's Motion for Disclosure. It modifies the 2016 Protective Order so DOJ "may produce any and all documents that it received from Boies Schiller & Flexner LLP, in response to a grand jury subpoena and pursuant to the April 9, 2019, order … in In re Grand Jury Subpoena, No. 19–MC–149 (CM)" under EFTA ([PDF](https://storage.courtlistener.com/recap/gov.uscourts.nysd.447706/gov.uscourts.nysd.447706.1367.0.pdf)).
  - [NOT_FOUND] No resulting DOJ posting appears in the index (§1).
- **Dkt 1371 (2026-11-13):**
  - [VERIFIED] It finds no basis to keep the 2020–2023 "Objecting Doe Submissions" sealed. The court "will publish" them by separate order unless a party moves for redactions within 30 days, which ends around 2026-12-14 ([PDF](https://storage.courtlistener.com/recap/gov.uscourts.nysd.447706/gov.uscourts.nysd.447706.1371.0.pdf)).
  - **Watch for the publication order.**

## 6. Palm Beach County Clerk: 2006 state grand jury

- Background: the July 2024 release (order of Judge Delgado; a [DocumentCloud copy](https://s3.documentcloud.org/documents/24785612/epstein-transcripts.pdf) was surfaced by search). [INFERRED]
- [NOT_FOUND] No 2026 update was found. Locations checked:
  - mypalmbeachclerk.com: every path, including `/`, returns 403 to automated clients.
  - Wayback CDX for `mypalmbeachclerk.com` URLs containing "epstein": `[]`.
  - Web search for 2026 clerk/state-attorney actions.
- [VERIFIED] DOJ re-hosts the related state dockets in Court Records:
  - [CA Florida Holdings (Palm Beach Post) v. Aronberg](https://www.justice.gov/epstein/doj-disclosures/court-records-ca-florida-holdings-llc-publisher-palm-beach-post-v-aronberg-no-50-2019-ca-014681-xxxx-mb) (EFTA02732399…)
  - [State v. Epstein 2006](https://www.justice.gov/epstein/doj-disclosures/court-records-state-florida-v-epstein-no-50-2006-cf-009454-axxx-mb-fla-15th-cir-ct-2006) (EFTA02823228…)
  - This is the addressable copy.

## 7. CourtListener / RECAP

Method: the REST v4 API needs a token. I found none in env, the repo (no `.env`) or `~/.config`, and anonymous calls return `401`. The HTML search returns 403 (CloudFront). What does work without auth:

- the Atom feed `https://www.courtlistener.com/feed/search/?type=r&order_by=dateFiled+desc&q=…` (supports `docket_id:` and `docketNumber:`)
- `storage.courtlistener.com/recap/gov.uscourts.{court}.{pacer_id}/….{doc}.0.pdf`

Caveat: **RECAP coverage only**. A "nothing in window" result means nothing was uploaded to RECAP, not that nothing was filed.

| Case | CL docket | In-window activity [VERIFIED via feed] | Entities |
|------|-----------|-----------------------------------|----------|
| US v. Maxwell, 1:20-cr-00330 (SDNY) / 25-cv-10468 (§2255) | [17318376](https://www.courtlistener.com/docket/17318376/united-states-v-maxwell/) | Pro se supplements with EFTA exhibits (Dkt 861–867, Jun–Aug). **Dkt 869 Opinion & Order denying §2255**: filed 2026-08-24, signed 2026-08-25, 67 pp. ([PDF](https://storage.courtlistener.com/recap/gov.uscourts.nysd.539612/gov.uscourts.nysd.539612.869.0.pdf)). Rule 59(e) motion (Dkt 874, 2026-10-21, exhibits up to 162 pp.). Gov't opposition Dkt 876 (2026-11-19, [PDF](https://storage.courtlistener.com/recap/gov.uscourts.nysd.539612/gov.uscourts.nysd.539612.876.0.pdf)). | Dkt 869 names: epstein, maxwell, brad_edwards, acosta, alfredo_rodriguez, juan_alessi, virginia_giuffre, sarah_kellen, mcc_manhattan |
| Giuffre v. Maxwell, 1:15-cv-07433 (now captioned Blatchford, as interim administrator of the Giuffre estate) | [4355835](https://www.courtlistener.com/docket/4355835/) | Dkt 1367 (08-11), 1368–1370 caption substitution (08-28 to 09-03), 1371 (11-13). See §5. | maxwell, virginia_giuffre, epstein |
| Doe 1 v. JP Morgan Chase & Co., 1:22-cv-10019-JSR | [65894178](https://www.courtlistener.com/docket/65894178/doe-1-v-jp-morgan-chase-co/) | Dkt 322–323 (08-25). Dkt 324 filed 11-16 under the caption "Jane Doe 1 … v. DEUTSCHE BANK AKTIENGESELLSCHAFT, DEUTSCHE BANK AG NEW YORK BRANCH, DEUTSCHE BANK TRUST COMPANY AMERICAS" (quoted as filed) | jp_morgan, deutsche_bank [INFERRED] |
| USVI v. JPMorgan, 1:22-cv-10904 | — | [NOT_FOUND] in feed for `docketNumber:"22-cv-10904"` | — |
| **New:** Phang v. Blanche, D.D.C. 1:26-cv-01417-EGS (filed 2026-04-27); appeals D.C. Cir. 26-5299 / 26-5334 / 26-5389 | [73246595](https://www.courtlistener.com/docket/73246595/phang-v-blanche/) | Suit to enforce EFTA. Orders to unredact or justify (June; Sept 16), mem. op. Dkt 65 (11-09). The D.C. Cir. clerk directed oral argument for March 2027 (12-04). | epstein; trump [INFERRED, news: FBI notes of a Trump accuser] |
| **New:** State of New Mexico v. DOJ, D.D.C. 1:26-cv-02762-AHA (filed 2026-08-05) | [73721948](https://www.courtlistener.com/docket/73721948/) | APA suit for unredacted Zorro Ranch files. Opposition to MTD, Dkt 18 (11-23). Exhibits include Oversight transcripts. | zorro_ranch [INFERRED, news], epstein |
| **New:** Doe v. FirstBank Puerto Rico / Molchonova, SDNY 1:26-cv-05327-JSR (filed 2026-06-24) | [73529283](https://www.courtlistener.com/docket/73529283/) | Dkt 87 (11-12) "Opinion and Order Granting Plaintiff's Motion for Class Certification" | epstein. FirstBank is **not in the graph** (candidate org). |
| **New:** Black v. House Oversight, D.D.C. 1:26-cv-03084-CKK; Black v. Garcia | [74743039](https://www.courtlistener.com/docket/74743039/), [75072184](https://www.courtlistener.com/docket/75072184/) | Complaints (09-03, 11-04). Exhibits include Black's 2026-06-26 transcript and the 07-24 NDA letter. | leon_black, dechert_llp [INFERRED] |
| Doe 1 v. United States, S.D. Fla. 9:25-cv-80880 (FTCA, 34 plaintiffs) | [70764931](https://www.courtlistener.com/docket/70764931/) | Very active. Order on the 4th amended complaint (Dkt 131, 09-01). Discovery disputes (Dkt 147–161, Nov). | epstein, acosta [INFERRED] |
| Doe v. Black, SDNY | [67633736](https://www.courtlistener.com/docket/67633736/doe-v-black/) | Fee dispute letter, Dkt 467 (08-07) | leon_black |
| FOIA suits: MSW Media v. DOJ 1:25-cv-02518; Greenspan v. DOJ 3:26-cv-07505; Democracy Defenders Fund v. DOJ; Freedom of the Press Foundation v. DOJ | [70999320](https://www.courtlistener.com/docket/70999320/), [73648578](https://www.courtlistener.com/docket/73648578/), [71168739](https://www.courtlistener.com/docket/71168739/), [75078958](https://www.courtlistener.com/docket/75078958/) | Ongoing. [UNCERTAIN] whether all are Epstein-specific; MSW Media's request concerns FBI Epstein-review training videos. | — |

## 8. Doe v. United States, 9:08-cv-80736 (CVRA)

- [VERIFIED] The RECAP docket [4502088](https://www.courtlistener.com/docket/4502088/doe-v-united-states/) has no entries after Dkt 479 (2020-01-10).
- [NOT_FOUND] No in-window filings, RECAP coverage only.
- DOJ re-hosts this docket in Court Records ([page](https://www.justice.gov/epstein/doj-disclosures/court-records-doe-v-united-states-no-908-cv-80736-sd-fla-2008)).
- **Do not merge it with Doe 1 v. United States, 9:25-cv-80880** (FTCA, §7). That is a different case and it is active.

## 9. Senate Finance Committee (Wyden)

- [VERIFIED] **"Looking the Other Way: How Wall Street Banks enabled Jeffrey Epstein's sex trafficking"**, dated 2026-08-04, 67 pp.
  - Live URL: https://www.finance.senate.gov/imo/media/doc/wyden_wall_street_epstein_report.pdf. It returns 403 to automated clients.
  - Text read from the Wayback capture: https://web.archive.org/web/20261028023445/https://www.finance.senate.gov/imo/media/doc/wyden_wall_street_epstein_report.pdf
  - Sections cover Bank of America and Leon Black's payments, 134 JPMC accounts, JPMC SAR delays, Deutsche Bank, and "key aides".
- [VERIFIED] **Entities named:** epstein, maxwell, jes_staley, leon_black, bill_gates, glenn_dubin, nadia_marcinkova, darren_indyke, richard_kahn, southern_trust, financial_trust, butterfly_trust, highbridge_capital, apollo, mc2_agency, deutsche_bank, bank_of_america, barclays, jp_morgan (308 "JPMC"/"JPMorgan" hits).
- [INFERRED] Other in-window items, surfaced by search on finance.senate.gov but not fetched (403):
  - 2026-06-04 [Wyden refers Leon Black findings to House Oversight](https://finance.senate.gov/ranking-members-news/wyden-refers-findings-on-leon-blacks-epstein-ties-to-house-oversight-committee)
  - 2026-06-03 [statement](https://www.finance.senate.gov/download/060326-wyden-statement&download=1)
- [NOT_FOUND] No Treasury SAR production. Treasury has not produced SARs, and S. 2746 (the Treasury records bill) was blocked on 2026-03-03, before the window.
- No API.

## 10. Congress: Epstein Files Transparency Act II

- [INFERRED] According to [CBS](https://www.cbsnews.com/news/epstein-files-senate-passes-bill-justice-department/), the House passed it 419-4 on 2026-12-01 and the Senate by unanimous consent on 2026-12-02. It awaits signature. It lets members of Congress, state AGs and survivors sue DOJ over EFTA compliance.
- [UNCERTAIN] Bill number. Introduced text H.R. 9694 is on [govinfo](https://www.govinfo.gov/content/pkg/BILLS-119hr9694ih/html/BILLS-119hr9694ih.htm). The govinfo [BILLSTATUS XML](https://www.govinfo.gov/bulkdata/BILLSTATUS/119/hr/BILLSTATUS-119hr9694.xml) still shows only the 2026-07-15 introduction, and its actions are internally inconsistent.
- If it is enacted, expect new DOJ releases. Watch https://www.justice.gov/epstein/doj-disclosures.

## 11. FAA aircraft registry

- **Bulk:** https://registry.faa.gov/database/ReleasableAircraft.zip
  - [VERIFIED] 73,167,107 bytes, `Last-Modified: Wed, 09 Dec 2026 05:58:26 GMT`.
  - [VERIFIED] The [download page](https://www.faa.gov/licenses_certificates/aircraft_certification/aircraft_registry/releasable_aircraft_download) says it is "refreshed daily at 11:30 pm central time". It contains Master, Dealer, Document Index, Aircraft Reference, **Deregistered Aircraft**, Engine Reference and Reserve N-Number files, all comma-delimited `.txt`.
- Per-tail lookup: `https://registry.faa.gov/AircraftInquiry/Search/NNumberResult?nNumberTxt={N}`. Results checked 2026-12-09 [VERIFIED]:

| Tail | Repo reference | Current FAA record |
|------|----------------|--------------------|
| N908JE | `documents.cue` (`FLIGHT-LOGS-N908JE`), `lolita_express` | Valid. Boeing 727-31, s/n 20115, registered to JET ASSETS INC, Cheyenne WY, cert. issued 2024-09-17, expires 2031-09-30 |
| N909JE | — | Reserved (2026-04-13) by an unrelated LLC. The page says "Reserved/Multiple Records", so history lives in the Deregistered file |
| N212JE | — | Reserved (2025-07-26) by an unrelated company |
| N331JE | — | Reserved (2025-07-25) by an unrelated company |
| N120JE | — | Reservation hold, "CANCELLED/NOT ASSIGNED" |
| N550JE | — | Now assigned to an unrelated 1960 Beech M35 (expired). Not Epstein-related; owner omitted (private individual) |

- Historical Epstein registrations must come from `DEREG.txt` in the ZIP. [INFERRED] I did not download the ZIP.
- Only N908JE is referenced in the repo. [VERIFIED by grep]

## 12. Internet Archive / DocumentCloud mirrors

- **Wayback.** CDX API: `https://web.archive.org/cdx/search/cdx?url=justice.gov/epstein/files/DataSet%20N/&matchType=prefix&output=json&fl=timestamp,original,statuscode,digest,length`.
  - [VERIFIED] It has, for example, the `DataSet 12.zip` capture of 2026-01-31 and daily captures of `/epstein/doj-disclosures`.
  - Digests on the index page change daily from CMS churn, so diff extracted link sets, not digests (method in §1).
  - Per-PDF digests can be compared with DOJ's current bytes to detect replacements.
  - The CDX API was intermittently "Temporarily Offline" during this research.
- **Internet Archive items.** These are third-party user uploads, not DOJ, and their provenance is unverified. Found via [advancedsearch](https://archive.org/advancedsearch.php?q=title%3A%28epstein%29&fl%5B%5D=identifier&output=json); 155 hits [VERIFIED]:
  - `efta_niema_zip` (546 GB, 2026-02-17)
  - `data-set-10_202603` (84 GB, 2026-03-06)
  - `www.justice.gov_epstein_files_DataSet_{4,5,6}.zip_20260203`
  - items titled "*Deleted from DOJ Site*" (`data-set-9-efta00040089`, `data-set-9-efta00041963`)
  - `epstein_efoia_index` ("633,842 DOJ Files")
- **Best baseline for diffing DOJ replacements and removals:**
  - the doj-rescan SHA-256 manifest (§14), which has `efta, dataset, status, content_length, sha256, last_modified` per file, combined with Wayback digests and a fresh HEAD/GET scan
  - [INFERRED] The 4,901 404s in that manifest are the removal list as of 2026-09-14.
- **DocumentCloud.** The API (`https://api.www.documentcloud.org/api/documents/search/?q=…`) returned a Cloudflare 403 from here. [UNCERTAIN] Coverage and usability are unknown. One relevant document was found by web search (Palm Beach transcripts, §6).

## 13. rhowardstone/Epstein-research-data

- [VERIFIED] Releases: `v5.2` (2026-03-23) and **`v6` (2026-11-22)**.
  - v6 re-OCRs 2,926,271 pages with Google Document AI. It keeps DOJ's text in `pages.text_doj` and the new OCR in `pages.text_content`, and adds handwriting and OCR-gain flags.
  - It ships 20+ SQLite `.db.gz` assets, including `knowledge_graph.db.gz`, `deposition_transcripts.db.gz`, `email_metadata.db.gz` (415 MB) and `ftc_v6_part_a{a,b,c}` (full-text corpus, ~4.4 GB, reassemble with `cat | gunzip`).
  - The FAISS index is *not* in v6.
  - License: CC BY-NC-SA 4.0.
  - Release page: https://github.com/rhowardstone/Epstein-research-data/releases/tag/v6
- [VERIFIED] Commits since 2026-04-25:
  - `571d78e` (2026-05-31, "structured data exports"): **a parentless root commit, so history was rewritten**. "3 commits in window" understates the actual change.
  - `888ffe9` (2026-11-23, README → v6)
  - `251ebd7` (2026-11-25, md5/sha256 manifest for 1,457,842 files, ~388 GB)
- [VERIFIED] `persons_registry.json` (the input to `scripts/rhowardstone_merge.py:20-23`) now has **1,614** entries, up from the 524 noted in `.kb`. It includes junk such as `{"name": "(b) (6)", "slug": "b-6"}`, a FOIA redaction code. A re-run of the merge needs filtering.
- The overlay `rhowardstone_ids.cue` has 82 mappings and was last changed 2026-03-07.
- Sibling repos:
  - [Epstein-research](https://github.com/rhowardstone/Epstein-research): reports, very active Sep–Dec 2026, including survivor-name withholdings.
  - [doj-rescan](https://github.com/rhowardstone/doj-rescan): §14.
- [NOT_FOUND] No Hugging Face dataset under `rhowardstone` (`/api/datasets?author=rhowardstone` → `[]`).

## 14. rhowardstone/doj-rescan

- [VERIFIED] Release [`hashes-2026-09-14`](https://github.com/rhowardstone/doj-rescan/releases/tag/hashes-2026-09-14), asset `doj-rescan-hashes-2026-09-14.csv.gz` (67 MB).
  - 1,393,164 rows; 1,388,257 have a SHA-256; 4,901 were HTTP 404 at scan time.
  - `last_modified` is DOJ's own header.
- This is derived data, but it is the only per-file record found of what justice.gov served.

## 15. epsteininvestigation.org: moved or gone?

**Answer: gone, not moved.** The site's own notice says it was retired ("wound down as of May 2026"). It names no successor for the dataset. The CSV/API endpoints now 308-redirect to the retirement page. The only remaining copies are Wayback captures from 2026-02-15.

Evidence:

- [VERIFIED] Live checks, 2026-12-09:
  - `https://www.epsteininvestigation.org/api/download/entities` → `308` → `/`. The apex domain 307s to www first.
  - `/api/download/{flights,relationships,emails}` and `/api/v1/entities` → `308` → `/`.
  - `/` serves `<title>Epstein Document Archive — Retired</title>`: "The Epstein Document Archive has been retired … wound down as of May 2026. The source documents remain publicly available: U.S. Department of Justice — Epstein Files Release; Jmail — alternative searchable archive."
  - The only outbound links are `https://www.justice.gov/epstein` and `https://jmail.ai`. **jmail.ai is offered as an alternative archive, not as the dataset's successor.**
  - `robots.txt` is `User-Agent: * / Disallow: /`. `/sitemap.xml` returns 404. The site is hosted on Vercel.
- [VERIFIED] Wayback CDX for `www.epsteininvestigation.org/`:
  - 2026-05-27 23:21: full site, title "Search 207,000+ … Documents", links to `/download` and `/developers`.
  - 2026-05-29 15:49: retirement page (13,642 bytes decompressed, identical to live).
  - **Retirement happened between 2026-05-27 and 2026-05-29.**
- [VERIFIED] Last good dataset copies:
  - https://web.archive.org/web/20260215114518id_/https://www.epsteininvestigation.org/api/download/entities: CSV with header `name,entity_type,slug,role_description,document_count,flight_count,email_count`, 95 data rows (the `/download` page said "96 records").
  - The same day's captures of `/api/download/flights`, `/relationships` and `/emails` (2026-02-15 11:45:17).
  - The 2026-05-10 entries are `warc/revisit` of the same content.
  - `/api/v1/*` was never captured.
- [VERIFIED] The archived `/download` (2026-04-23) and `/developers` pages documented only on-site endpoints (`/api/download/*`, `/api/v1`). They linked no GitHub, Hugging Face, Kaggle or Zenodo mirror.

How the repo references it:

- `scripts/epstein_archive_sweep.py:4,11,23`: `ARCHIVE_URL = "https://www.epsteininvestigation.org/api/download/entities"`.
- `scripts/epstein_archive_sweep.py:185`: emits the URL in the generated header.
- `epstein_archive_ids.cue:2`: `// Source: https://www.epsteininvestigation.org/api/download/entities`.

## Addressability (for intake policy)

1. **House Oversight releases.**
   - [VERIFIED] Transcripts and reports have stable per-document URLs (`https://oversight.house.gov/wp-content/uploads/YYYY/MM/{Name}-Transcript.pdf`). They do not carry per-document IDs.
   - [VERIFIED] Estate productions carry Bates numbers with the `HOUSE_OVERSIGHT_` prefix (for example `HOUSE_OVERSIGHT_000400`, cited in the 2026-11 report). The report also cites 71 DOJ `EFTA########` IDs.
   - [VERIFIED] Some items are only on Google Drive or Dropbox links: the Kellen transcript, and the Acosta transcript on Dropbox.
   - [NOT_FOUND] No machine-readable name index. Checked the sitemaps, the release feed, and the WP REST API (401). Content is PDF with a text layer only.
2. **Grand jury transcripts.**
   - [VERIFIED] **FL federal 2005/2007** (In re Grand Jury 05-02 & 07-103): DOJ Court Records page, one PDF per EFTA ID (EFTA02819479 …). Addressable the same way as the data sets, by EFTA ID and stable URL.
   - [INFERRED] **SDNY 2019 (Epstein) and 2020 (Maxwell)**: DOJ Court Records pages for 19-cr-490 and 20-cr-330, also by EFTA ID. [UNCERTAIN] which EFTA files are the transcripts, since the listings show only IDs.
   - [INFERRED] **Palm Beach state 2006**: released 2024 through the Palm Beach Clerk (site returns 403 here). DOJ re-hosts the related state dockets with EFTA IDs (§6). There is no clerk-side ID scheme I could inspect. [NOT_FOUND]
   - Court-side orders are on CourtListener/RECAP, addressable by `docket_id` + document number.
3. **epsteininvestigation.org.** [VERIFIED] **Gone, not moved.** It was retired between 2026-05-27 and 2026-05-29 by the operator's own notice. No successor dataset is named (jmail.ai is only an "alternative searchable archive"). `robots.txt` disallows all. The last copies are Wayback captures from 2026-02-15 (§15).

## Suggested follow-ups

The `data-refresh-2026-12` ticket links below resolve on `main` (commit `22047c8`). That directory is not on this research branch's base.

- **Ticket 02:** [`docs/tasks/data-refresh-2026-12/issues/02-research-new-releases.md`](tasks/data-refresh-2026-12/issues/02-research-new-releases.md). Link this file under `## Answer`. Not done here, because tickets were out of scope.
- **Ticket 01** (sweep refresh): [`01-refresh-existing-sweeps.md`](tasks/data-refresh-2026-12/issues/01-refresh-existing-sweeps.md).
  - `epstein_archive_sweep.py` cannot be fixed against the live site. The options are to point it at the Wayback `id_` capture (`20260215114518`) as a frozen source, or to retire SRC-002.
  - `rhowardstone_merge.py` needs a junk filter for the 1,614-entry registry.
- **Ticket 03** (intake policy): [`03-intake-policy-grilling.md`](tasks/data-refresh-2026-12/issues/03-intake-policy-grilling.md). Candidates:
  - **Oversight witnesses not in the graph:** Ted Waitt, Doug Band, Tova Noel.
  - **FirstBank Puerto Rico** (an org with a certified class action).
  - Whether to model **2026 cases** (Phang v. Blanche, New Mexico v. DOJ, Black v. House Oversight) as `documents` entries.
  - The 2026-11 Oversight report and the Wyden report as `documents` with `mentions` maps (entity lists above).
- **CourtListener integration:** [`docs/tasks/002-courtlistener-integration.md`](tasks/002-courtlistener-integration.md).
  - Get a free API token. Until then, the Atom feed and `storage.courtlistener.com` work for discovery and PDFs.
  - Docket IDs to seed: 17318376, 4355835, 65894178, 73246595, 73721948, 73529283, 74743039, 70764931, 4502088, 70892755.
- **Watch items:**
  - Preska's publication order for the Objecting Doe submissions (after ~2026-12-14).
  - EFTA II signature and any DOJ Data Set 13.
  - The Phang D.C. Cir. argument (March 2027).
- **Source-catalog note:** the justice.gov, Oversight and Senate Finance sites all block plain automated clients in places (403 on DS13/14 and `/multimedia-search`; Oversight WP REST API 401; finance.senate.gov 403). Scripts should expect to fall back to Wayback.
