// Architecture decisions for the unify-graph investigation model
package kb

import "quicue.ca/kg/core@v0"

_decisions: {
	d001: core.#Decision & {
		id:        "ADR-001"
		title:     "PROV-O provenance backbone for enrichment pipeline"
		status:    "accepted"
		date:      "2026-03-07"
		context:   "The Epstein Files Transparency Act (Nov 2025) triggered 3.5M pages of DOJ releases. Multiple community structured-data projects emerged. Nobody tracks provenance with W3C standards — only SHA hashes and ad-hoc notes."
		decision:  "Every entity, connection, and evidence citation carries PROV-O derivation metadata. Each source is a prov:Agent, each sweep a prov:Activity, each datum a prov:Entity with prov:wasDerivedFrom."
		rationale: "Provenance is defensive (answers 'where did this come from?' when DOJ removes 48K files) and differentiating (only Epstein dataset with W3C-standard lineage). The quicue.ca/kg framework already provides #SourceFile, #CollectionProtocol, #PipelineRun, #Derivation — no new types needed."
		consequences: [
			"Every enrichment script must emit provenance metadata alongside CUE overlays",
			"New .kb/ knowledge base tracks decisions, insights, derivations, and source registry",
			"#DataSource enum in vocab.cue expands to cover new sources",
			"PROV-O projection becomes a new export target: cue export .kb/ -e provenance",
		]
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d002: core.#Decision & {
		id:        "ADR-002"
		title:     "Curated graph — enrich 132, do not ingest 23K"
		status:    "accepted"
		date:      "2026-03-07"
		context:   "Epstein Document Archive has 23K entities, Epstein Exposed has 1,480 persons. unify-graph has 132 curated entities with deep connection metadata, evidence citations, and cluster assignments."
		decision:  "Match our 132 entities against external registries by name + external IDs. Store matched external IDs. Pull enrichment for matches only. Flag high-value untracked entities (100+ doc mentions) for manual review."
		rationale: "The graph's value is curation and structure, not comprehensiveness. Ingesting 23K entities would dilute evidence quality and overwhelm the D3 visualization. External IDs provide lookup handles without bloating the model."
		consequences: [
			"Entity count stays ~140-150 (existing 132 + a few new high-value additions)",
			"external_ids field grows: epstein_archive, epstein_exposed, rhowardstone",
			"Deduplication is CUE unification — conflicts surface as validation errors",
		]
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d003: core.#Decision & {
		id:        "ADR-003"
		title:     "Flat .kb style with vendored quicue.ca/kg"
		status:    "accepted"
		date:      "2026-03-07"
		context:   "unify-graph is a standalone CUE project (module: unify.creeps). The .kb convention has two styles: multi-graph (subdirectories, each a separate package) and flat (all in root .kb/, one package)."
		decision:  "Use flat style (like grdn) with quicue.ca/kg vendored into .kb/cue.mod/pkg/. Do not add quicue.ca/kg as a dependency of the main unify.creeps module."
		rationale: "The .kb/ is a separate CUE module — it has its own cue.mod/ and validates independently. This avoids coupling the investigation model to the kg framework while still getting typed knowledge base entries."
		consequences: [
			".kb/ is a separate CUE package (package kb), validated independently from ./...",
			"kg types vendored — updates require manual copy from quicue.ca/.kb/cue.mod/pkg/",
			"Main CUE model (package creeps) and .kb (package kb) do not cross-reference",
		]
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d004: core.#Decision & {
		id:      "ADR-004"
		title:   "Promotion rule — candidate to #Entity"
		status:  "accepted"
		date:    "2026-12-09"
		context: "The December 2026 refresh found ~1,528 unmatched rhowardstone registry entries and ~1,764 unmatched Epstein Exposed persons. ADR-002 said to flag untracked entities with 100+ doc mentions and keep the graph at ~140-150. Doc count turned out to measure how often someone appears in logs and inboxes (pilot Larry Visoski: 27,747 docs), not their place in the network. The raw pools also contain surname-only duplicates of existing entities ('Trump', 'Wexner') and alias misses ('Prince Andrew' vs 'Andrew Mountbatten-Windsor')."
		decision: """
			A candidate is promoted to #Entity only when all four hold:
			1. It survives dedup against existing entity names and aliases.
			2. It appears in at least 2 independent extractions (different parties; the same underlying corpus is allowed).
			3. It has at least 1 connection to an existing entity, backed by at least 1 registered document.
			4. A human approves it.
			Doc and flight counts only rank the review queue. They are never a gate.
			Excluded classes are never promoted: victims or alleged victims who have not publicly self-identified; minors; names redacted in the source; surname-only or unresolvable names; places or organisations with no connection to an existing entity; people whose only appearance is a contact book or phone list.
			Staff (pilots, assistants, house managers) are not an excluded class.
			"""
		rationale: "Two independent extractions show the name is real and resolved. A documented connection to the existing graph shows it matters to this investigation and keeps it connected in the D3 views. Human review stays because the cost of a wrong or harmful addition (naming a victim, conflating two people) is high and hard to undo once published."
		consequences: [
			"Replaces ADR-002's '100+ doc mentions' clause and its ~140-150 ceiling; the rest of ADR-002 stands",
			"#Entity gains `aliases?: [...string]`; every sweep matches on name + aliases, and dedup uses the same list",
			"Sweeps emit a ranked candidate list (not CUE entities); promotion is a manual edit to people.cue/organizations.cue",
			"Unmatched existing entities (prince_andrew, ken_starr, pam_bondi, eva_dubin) are fixed by adding aliases, not by fuzzy-match tuning",
		]
		related: {"ADR-002": true, "REJ-001": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d005: core.#Decision & {
		id:      "ADR-005"
		title:   "Source roles, and evidence must resolve to a registered document"
		status:  "accepted"
		date:    "2026-12-09"
		context: "Sources contribute different things: identifiers, document citations, new names. This was implicit per script. Evidence citations were bare EFTA ID strings. documents.cue registers 14 documents while duggan_evidence.cue cites hundreds, so most citations are dangling and the dangling-evidence report is noise."
		decision: """
			Every source in .kb/sources.cue has a role: ID overlay, evidence, candidate feed, or a combination.
			SRC-002 Epstein Archive: ID overlay, defunct and frozen. SRC-003 Epstein Exposed: ID overlay + candidate feed. SRC-004 rhowardstone: ID overlay + candidate feed. SRC-007 DugganUSA: evidence. SRC-008 OpenSanctions, SRC-009 LittleSis, SRC-010 Wikidata: ID overlay only.
			An evidence citation counts only if its document is registered. Sweeps that cite documents also emit #Document stubs (doc_id, doc_type, source, mentions) into a generated file.
			Connections that external sources assert between existing entities enter only as connection_details with confidence "low" and no rel_type, until a registered document backs them. They are never added to `connections` without a document.
			A defunct source's ID overlay is kept frozen with a last-verified date. A successor dataset is a new source ID, not a rename.
			"""
		rationale: "Explicit roles stop an ID-overlay source from quietly adding entities or claims. Requiring resolvable documents makes the dangling-evidence report mean 'real gap'. Low-confidence staging keeps external connection claims visible without promoting them to fact."
		consequences: [
			"sources.cue entries gain role and status fields (the kg #SourceFile allows extension, or a local wrapper is needed)",
			"Backfill #Document stubs for existing DugganUSA citations",
			"duggan_sweep.py, and any future evidence-role sweep, emits documents_generated.cue alongside the evidence overlay",
			"rhowardstone connections are NOT imported (reversed by ADR-008: CC BY-NC-SA licence); external connection staging applies to other sources",
		]
		related: {"ADR-001": true, "ADR-004": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d006: core.#Decision & {
		id:      "ADR-006"
		title:   "Source onboarding, candidate lifecycle, and roles for SRC-012..021"
		status:  "accepted"
		date:    "2026-12-09"
		context: "The December 2026 refresh adds ten registered sources (SRC-012..021, catalogued in docs/sources/README.md) on top of eleven existing ones, and the candidate feeds produce thousands of unmatched names. Without a fixed onboarding bar and a persistent candidate record, each refresh would re-review the same names and new sources could change the graph before their terms or provenance are known."
		decision: """
			Onboarding: before a source's first sweep may change the graph, it needs (1) a .kb/sources.cue entry with role, status (active|defunct), licence and URL; (2) a #DataSource enum value; (3) an external_ids key if its role includes ID overlay; (4) a sweep script that emits ADR-001 provenance and writes its overlay to a file; (5) terms that allow redistributing what we store. Store IDs and short citations, never full text.
			Candidates live in .kb/candidates.cue (package kb, outside the published graph) with status pending|promoted|rejected|excluded and a one-line reason. Rejected and excluded candidates stay suppressed. A sweep re-raises one only when it gains a new independent extraction or a new document.
			Each refresh reviews at most 20 candidates, ranked by cross-source count and then doc count.
			Only candidate feeds (SRC-003, SRC-004) raise candidates. Evidence sources, DugganUSA included, corroborate a candidate and count as an extraction under ADR-004. A name found only in an evidence source can be added by a human, under the same rule.
			A fourth role, mirror: a mirror adds no citations or IDs. It only records alternate locations and snapshots for existing #Documents and flags documents removed from the original.
			Roles: SRC-012 Palm Beach Clerk, SRC-014 Maxwell appeal, SRC-015 DOJ OPR/OIG, SRC-016 Senate Finance, SRC-020 MuckRock: evidence. SRC-013 Doe v. US: evidence + CourtListener ID overlay. SRC-017 USVI probate: evidence, deferred. SRC-018 FAA registry: evidence + N-number ID overlay for Aircraft entities only. SRC-019 SEC EDGAR: evidence + CIK ID overlay for organisations. SRC-021 Internet Archive/DocumentCloud: mirror. OpenCorporates (not yet registered): ID overlay for organisations only, never a candidate feed.
			"""
		rationale: "A fixed onboarding bar keeps provenance (ADR-001) and licensing checked once per source rather than per sweep. Persisting rejections makes review effort cumulative. The review cap keeps each refresh finishable. Restricting who may raise candidates stops dockets and corporate registries from flooding the queue with lawyers and directors. The mirror role keeps a second copy of SRC-001 from double-counting evidence."
		consequences: [
			"New #Candidate schema and .kb/candidates.cue",
			"#DataSource enum gains values for SRC-012..021 as each is onboarded",
			"external_ids gains faa (N-number) and sec_cik keys",
			"#Document gains optional mirror fields (alternate URL, snapshot date, removed_from_origin)",
			"Merge worktree-epstein-source-catalog before adding role/status fields to sources.cue",
		]
		related: {"ADR-001": true, "ADR-004": true, "ADR-005": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d007: core.#Decision & {
		id:      "ADR-007"
		title:   "Undocumented entities are allowed and visibly tracked"
		status:  "accepted"
		date:    "2026-12-09"
		context: "ADR-004 rule 3 required a promoted candidate's connection to be backed by a registered document. Only 14 documents are registered, and on 2026-12-09 112 of the 135 existing entities had no evidence key resolving to a registered document (3 had no evidence at all). Requiring a document would block almost every promotion until the #Document backfill lands, while the entity itself may be well established by independent extractions."
		decision: """
			ADR-004 rule 3 becomes: at least 1 connection to an existing entity. The connection is staged in connection_details at confidence "low" (ADR-005) until a registered document backs it. Rules 1, 2 and 4 and the excluded classes are unchanged. This applies to people and organisations alike.
			Whether an entity is documented is derived, never hand-set: an entity is documented when at least one of its evidence keys resolves to a registered #Document. CUE computes it and exports it with each entity.
			Undocumented entities are visible and filterable: the D3 views draw them distinctly, the entity panel says so, a filter can hide or show them, and the validation report lists them as a gap (not an error).
			"""
		rationale: "A derived flag cannot drift from the document registry. Showing the state openly keeps the graph honest about how well each entity is sourced without blocking curation on the backfill. Keeping the connection requirement keeps new entities attached to the investigation."
		consequences: [
			"ADR-004 rule 3 amended as above",
			"validate.cue/exports.cue compute a per-entity documented flag; a new undocumented_entities report section",
			"Site: distinct styling, panel note, and a documented/undocumented filter in every view that lists entities",
			"Expected starting state: 112/135 undocumented until the DugganUSA #Document backfill (ADR-005)",
			"No automatic demotion: undocumented entities are reviewed first in each refresh, and a human keeps or demotes them",
			"The filter defaults to show all; the DugganUSA #Document backfill is sequenced before the viz filter ticket",
		]
		related: {"ADR-004": true, "ADR-005": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d008: core.#Decision & {
		id:      "ADR-008"
		title:   "Ingest shape for SRC-005/006 and source updates from the December 2026 research"
		status:  "accepted"
		date:    "2026-12-09"
		context: "Research for ticket 02 (docs/new-releases-2026-12-research.md) found: House Oversight items are PDFs at stable URLs, estate items carry HOUSE_OVERSIGHT_ Bates numbers, and there is no name index. The grand jury transcripts are EFTA-numbered DOJ Court Records PDFs behind an age check. epsteininvestigation.org retired in May 2026 with no successor. rhowardstone's structured data is now CC BY-NC-SA 4.0. Epstein Exposed has an anonymous v2 export. No new DOJ data set came out between 2026-04-25 and 2026-12-09."
		decision: """
			SRC-005 House Oversight (evidence): one #Document per item, keyed by Bates ID (HOUSE_OVERSIGHT_nnnnnn) where present, else a URL-derived slug (HOC-<witness>-<date>). doc_type deposition for transcribed interviews, plus a new report type. mentions come from matching entity names and aliases against the PDF text. We store IDs, URLs and short citations only. EFTA IDs cited in Oversight reports become citations to SRC-001 documents.
			SRC-006 grand jury transcripts are not a separate sweep. They become a doc_type grand_jury_transcript tag on SRC-001 #Documents, from a hand-curated list of EFTA IDs. SRC-012 Palm Beach is deferred (the clerk blocks automated clients); use DOJ's EFTA re-hosts.
			SRC-004 rhowardstone stays ID overlay + candidate feed (slugs and names, with attribution). Its connections and annotations are not imported, which reverses that part of ADR-005. Amended by ADR-009: v6 is a lead only and does not count as an extraction.
			SRC-003 Epstein Exposed: the sweep moves to the anonymous v2 /export/persons CSV.
			SRC-002 is defunct. Its frozen overlay's provenance points at the 2026-02-15 Wayback captures. It is not re-ingested.
			New: rhowardstone/doj-rescan SHA-256 manifest registered as a mirror (SRC-022), the baseline for DOJ change detection. The Wyden 'Looking the Other Way' report falls under SRC-016 and the 2026 CourtListener cases (Phang v. Blanche, New Mexico v. DOJ, Doe v. FirstBank PR, Black v. House Oversight) under SRC-011, both as evidence. Epstein Files Transparency Act II is watch-only; re-run 02 when it is signed.
			Human nominations from the Oversight transcripts (Ted Waitt, Doug Band, Hillary Clinton, Tova Noel) enter .kb/candidates.cue as pending, nominated_by human.
			"""
		rationale: "Neither SRC-005 nor SRC-006 has a name index, so they are evidence sources that resolve to addressable documents, not entity feeds. Treating SRC-006 as a subset of SRC-001 avoids double-registering the same EFTA files. Copying rhowardstone's connection analysis could make the published dataset a ShareAlike adaptation; IDs and names are facts and need only attribution."
		consequences: [
			"#Document doc_type gains report and grand_jury_transcript",
			"New sweep: house_oversight sweep emitting #Document stubs + evidence overlay",
			"Hand-curated EFTA list for grand jury transcripts",
			"epstein_exposed_sweep.py moves to API v2 export",
			"Attribution for SRC-004 in sources.cue and on the site",
			"CourtListener sweeps (SRC-011/013/014) are blocked on an API token from the maintainer",
		]
		related: {"ADR-005": true, "ADR-006": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d009: core.#Decision & {
		id:      "ADR-009"
		title:   "Licence boundary: non-commercial sources are internal leads; published graph stays CC BY 4.0"
		status:  "accepted"
		date:    "2026-12-09"
		context: "The site publishes the graph under CC BY 4.0 (site/index.html), which lets anyone reuse it commercially. rhowardstone v6 is CC BY-NC-SA 4.0 and OpenSanctions data is non-commercial. The maintainer's own use is non-commercial, but the published licence would grant others rights we do not hold. ADR-007 allows undocumented entities and ADR-008 let rhowardstone names count as an extraction. The source-catalog session relayed a 'leads-only' decision for v6."
		decision: """
			Internal use is unrestricted: non-commercial sources (rhowardstone v6, OpenSanctions) may be used freely for matching, ranking, review sheets and gitignored caches.
			Publication (package creeps, site/data) carries only facts from CC BY-compatible or public-domain sources (Epstein Exposed, DugganUSA, government and court documents, Wikidata), plus bare identifiers with attribution. The v3-era rhowardstone IDs (public-domain era) and OpenSanctions IDs stay as bare identifiers. No properties derived from non-commercial data are published.
			rhowardstone v6 is a lead: it does not count as an extraction under ADR-004 rule 2. Undocumented entities (ADR-007) remain allowed, but their published name and connections must rest on a non-NC extraction or a primary document.
			Excluded candidates in a protected class (victims who have not publicly self-identified, minors) are committed only as a salted hash. The name and salt live in a gitignored local file. Other rejected or excluded candidates stay in plain text.
			"""
		rationale: "Separating internal use from publication keeps all the research value of non-commercial sources without relicensing the site or publishing data we cannot sublicense. Hashing protected exclusions keeps suppression working without publishing the names the exclusion exists to protect."
		consequences: [
			"Amends ADR-008: SRC-004 v6 is leads-only, not an extraction",
			"sources.cue: SRC-004 and SRC-008 get licence notes stating 'internal use; publish IDs only'",
			"candidate_sweep.py tracks rhowardstone as a lead field, not in extractions",
			"#Candidate gains a hashed key form for protected exclusions; a gitignored .kb/candidates.local.cue (or similar) holds names and salt",
			"The source-catalog branch's SRC-004 description and catalog row align with this ADR",
		]
		related: {"ADR-004": true, "ADR-007": true, "ADR-008": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d010: core.#Decision & {
		id:      "ADR-010"
		title:   "Publish facts, never expression: maximally permissive licence stance"
		status:  "accepted"
		date:    "2026-12-09"
		context: "Ticket 26 (docs/source-licences-2026-12-research.md) verified each source's terms. DugganUSA has only draft terms ('do not pass it on', no open licence), which conflicts with ADR-009 treating it as CC BY-compatible. The doj-rescan manifest has no licence. MuckRock bans scraping and derivative use. The maintainer asked to be as permissive as possible without infringing."
		decision: """
			Rule: we publish facts and identifiers from any source, with attribution, and never copy a source's expression (its prose, descriptions, summaries, curated selections or annotations). Facts are not copyrightable. Government records (DOJ EFTA, court filings, Congress) are public domain and may be quoted briefly.
			DugganUSA (SRC-007): publish the EFTA IDs (DOJ's own), the fact that a DOJ document mentions an entity, and a document-type label. These are verifiable from the DOJ record itself. Attribute 'citations found via DugganUSA'. Never publish DugganUSA-authored text. Stub descriptions are either generic or one short line of the DOJ document's own text. Amends ADR-009, which called DugganUSA CC BY-compatible: it is 'facts-only, attributed'.
			doj-rescan (SRC-022): publish SHA-256 hashes and scan dates (reproducible facts about public DOJ files), attributed.
			LittleSis (SRC-009, CC BY-SA 4.0) and OpenSanctions (SRC-008, CC BY-NC 4.0): bare IDs plus attribution only (unchanged, ADR-009).
			rhowardstone v6 (SRC-004): leads only (unchanged, ADR-009).
			CourtListener (SRC-011): docket IDs and filing metadata are published. Bulk data is under the Public Domain Mark; the API terms' FCRA restriction does not apply to this use.
			MuckRock (SRC-020): no automated sweeps. Individual FOIA-released government documents may be cited by hand.
			"""
		rationale: "Copyright protects expression, not facts (Feist). Separating facts from expression lets every source contribute what it legitimately can to a CC BY 4.0 site. The contractual 'do not pass it on' in DugganUSA's draft terms is addressed by publishing only facts verifiable in the DOJ record."
		consequences: [
			"ADR-009's DugganUSA classification is amended: facts-only, attributed",
			"duggan_sweep.py online-mode descriptions are capped at one short line of DOJ text; never DugganUSA prose",
			"sources.cue licence/attribution text for SRC-007 and SRC-022 states the facts-only basis",
			"Asking DugganUSA for explicit permission would remove the remaining contractual ambiguity",
		]
		related: {"ADR-009": true, "ADR-006": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d011: core.#Decision & {
		id:      "ADR-011"
		title:   "Candidate corroboration from held documents; unverified candidate names committed only as hashes"
		status:  "accepted"
		date:    "2026-12-09"
		context: "Ticket 17's first sweep produced 1,930 candidates and none with the two independent extractions ADR-004 rule 2 requires. ADR-009 makes rhowardstone v6 a lead, DugganUSA was not queried, and the four human nominations were not given their Epstein Exposed slugs. The committed .kb/candidates.cue also carried sweep-raised names in plain text. Only one registry entry was tagged as a victim, so a victim who never self-identified could appear by name in a committed file."
		decision: """
			Corroboration (ADR-004 rule 2): besides candidate feeds, an extraction may come from (1) a registered document in the graph whose own text names the candidate, read from the sweeps' gitignored text caches (House Oversight transcripts and report, Senate Finance report, CourtListener filings, grand jury transcripts); and (2) a DugganUSA name search, bounded to the top 100 pending candidates by Exposed document count, recording EFTA IDs only (facts, ADR-010). Each such extraction records its document ID. rhowardstone v6 stays a lead.
			Human nominations: the sweep may fill extractions (not status) on human-nominated candidates.
			Privacy: a sweep-raised candidate is committed in plain text only if the source itself marks the person as a public figure or role holder (e.g. Exposed category, a named role in a public record) or a human has verified public self-identification. Every other candidate is committed only under its salted key_hash. The plain name and salt stay in the gitignored .kb/candidates.local.cue. Promotion review (ticket 18) reads names locally.
			"""
		rationale: "Documents we already hold are independent of the candidate feeds and are primary records, so they are the strongest corroboration available. A bounded DugganUSA query adds coverage without a bulk sweep. Hashing by default is the only safe setting when victim status cannot be reliably detected from the data, and costs reviewers nothing because names stay available locally."
		consequences: [
			"Amends ADR-004 rule 2's sources and ADR-006's candidate record; ADR-009 unchanged",
			"candidate_sweep.py gains document-text corroboration and a bounded DugganUSA query",
			"Committed candidates.cue holds mostly hashes; candidateQueue shows names only when the local file is present",
			"Ticket 17 reworked before merge; its earlier branch with plain names is not merged",
			"Amended by ADR-014: CourtListener filings and grand jury transcripts are not document-text sources; only House Oversight and Senate Finance text is read",
		]
		related: {"ADR-004": true, "ADR-006": true, "ADR-009": true, "ADR-010": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d012: core.#Decision & {
		id:      "ADR-012"
		title:   "DugganUSA corroboration is not capped at 100"
		status:  "accepted"
		date:    "2026-12-09"
		context: "ADR-011 bounded the DugganUSA name search to the top 100 pending candidates by Exposed document count. After the first promotion review (ticket 18) only 163 of 1,930 candidates had the two independent extractions ADR-004 rule 2 requires; 1,569 had only an Epstein Exposed extraction. The maintainer asked whether the graph was being held small on purpose. ADR-004 had already removed ADR-002's ~140-150 ceiling, so the remaining limits are the 100-candidate DugganUSA bound and the review queue's 20 per batch."
		decision: """
			candidate_sweep.py may query DugganUSA for every pending candidate with an Exposed extraction (--duggan-top 0); the default stays 100. Everything else in ADR-011 stands: EFTA IDs only (ADR-010), one query per candidate, the gitignored cache, and a stop at the first rate-limit refusal so a later run resumes from the cache.
			The graph has no size target. ADR-004's per-candidate gates (dedup, two independent extractions, a connection to an existing entity, human approval, the excluded classes) decide what enters. Review continues in batches of at most 20.
			"""
		rationale: "The bound was a cost guard, not a quality rule. Each DugganUSA hit is a DOJ EFTA ID, an independent primary record, and corroboration only makes a candidate eligible for human review; it never promotes anyone. Lifting it lets the 2-source rule work across the whole pool instead of only the most-mentioned names."
		consequences: [
			"Amends ADR-011's 'bounded to the top 100' clause; restates that ADR-004 removed ADR-002's ceiling",
			"candidate_sweep.py gains --duggan-top N (0 = all)",
			"A full run is about 1,700 queries; on a rate-limited key it completes over several runs from the cache",
			"More candidates reach the review queue; batches stay at 20",
		]
		related: {"ADR-002": true, "ADR-004": true, "ADR-010": true, "ADR-011": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d013: core.#Decision & {
		id:      "ADR-013"
		title:   "kabasshouse DOJ OCR corpus as a candidate-corroboration extraction"
		status:  "accepted"
		date:    "2026-12-09"
		context: "After ADR-012, 168 pending candidates have the two independent extractions ADR-004 rule 2 requires; most have only an Epstein Exposed extraction. The DugganUSA name search is rate-limited. The Hugging Face dataset kabasshouse/epstein-data (CC BY 4.0) holds full text for 1,424,673 DOJ EFTA files: 856k OCR'd with Gemini 2.5 Flash Lite by kabasshouse, and 531,279 DataSet 9 files imported as Tesseract text from rhowardstone/Epstein-research-data (now CC BY-NC-SA, SRC-004). Each documents row's file_key is the file's EFTA ID. The dataset also ships ML-recovered text from under DOJ redaction bars (recovered_redactions) and a persons registry with a victim category. The maintainer approved its use on 2026-12-09."
		decision: """
			The documents layer is a corroboration extraction under ADR-004 rule 2 and ADR-011: kabasshouse is a different party from Epstein Exposed and DugganUSA, and reading the same DOJ corpus is allowed. Source key `doc:doj_ocr`, value the smallest matching EFTA ID, as for the other document sources.
			A hit counts only in a row whose file_key is an EFTA ID, whose text kabasshouse produced (ocr_source is not \"tesseract-community\": null, gemini-* or olmocr) and that is not a photo (is_photo false). Rows keyed by other identifiers (DOJ-OGR, HOUSE_OVERSIGHT, court exhibit numbers; 43,742 rows) are skipped. Tesseract-community rows (445,026 in DataSet 9, the rest House Oversight) are rhowardstone's OCR, so counting them would turn a SRC-004 lead (ADR-009) into an extraction; their hits are counted in the sweep log only. Photo rows hold Gemini's own descriptions, which can name people by face, not DOJ text.
			Matching is the ADR-011 rule: the candidate's full name or a full-name alias, exact after the same normalisation as the other document sources, never a surname, never fuzzy, and "X Jr." is not "X". Every pending candidate that is not protected is searched, including rhowardstone-only ones: one pass over the corpus checks all names at once, so the cost does not grow with the pool, and a hit never promotes anyone (ADR-004 rules 3 and 4 still apply). Protected candidates are never searched.
			Internal use only. Only EFTA IDs (DOJ identifiers, facts under ADR-010) are committed or published. No dataset text, entity rows, summaries or document-type labels are committed. The corpus lives in the gitignored .cache/doj-ocr/, pinned by dataset commit sha and a per-file sha256; the sweep refuses a cache that does not match the pins. ADR-011's privacy rule is unchanged: a candidate with no public basis stays hashed, and so does its EFTA ID.
			Hard rules: the recovered_redactions layer is never downloaded or used, because DOJ redacted victims' names. The persons registry's victim category may only be used to exclude or protect a candidate, never to add or corroborate one; the sweep does not fetch persons today (its 1,614 rows look like the rhowardstone v6 registry the sweep already reads). DataSet 9 text may carry rhowardstone's NC licence, so it stays internal like everything else.
			"""
		rationale: "A full-text corpus covering nearly the whole DOJ release gives every pending candidate an offline, rate-limit-free check against primary documents, recording only DOJ's own identifiers. Restricting hits to kabasshouse's own Gemini text keeps the extraction independent of rhowardstone. Skipping photo descriptions and redaction recoveries keeps model guesses about identity out of corroboration."
		consequences: [
			"Maintainer decision 2026-12-09: doc:doj_ocr counts for rule 2, but the review queue ranks candidates with a strong extraction (any source other than the Exposed feed and doc:doj_ocr) first and marks the rest weak_only",
			"#SourceRole gains \"extraction\": a source that only corroborates candidates; it cites no evidence, emits no #Document stubs and raises no candidates. No #DataSource value is needed, since nothing enters the graph",
			"scripts/doj_ocr_fetch.py downloads the 15 documents parquet files plus LICENSE and PROVENANCE.md at the pinned commit and verifies their sha256",
			"candidate_sweep.py gains --doj-ocr (off by default) and the doc:doj_ocr extraction",
			"Reading the parquet needs the zstd command-line tool; Python stays stdlib-only",
			"The first write of doc:doj_ocr to candidates.cue is its own commit, after ticket 18's candidates.cue changes merged",
		]
		related: {"ADR-004": true, "ADR-009": true, "ADR-010": true, "ADR-011": true, "ADR-012": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}

	d014: core.#Decision & {
		id:      "ADR-014"
		title:   "Document-text corroboration reads House Oversight and Senate Finance text only"
		status:  "accepted"
		date:    "2026-12-10"
		context: "ADR-011 listed CourtListener filings and grand jury transcripts among the registered documents whose own text can corroborate a candidate. candidate_sweep.py has never read either: the CourtListener cache holds docket party lists, not the text of registered #Documents, and no grand jury transcript text is held, by design (SRC-006 is a set of tags on SRC-001 documents). Ticket 65 found the mismatch."
		decision: """
			The document-text extractions under ADR-011 (1) are doc:house_oversight (registered HOC-* documents, text in the sweep's gitignored cache) and doc:senate_finance (the Wyden report). CourtListener filings and grand jury transcripts are not document-text sources. The sweep is unchanged; this records what it does.
			Adding another document-text source needs its registered documents' own text in a gitignored cache and the ADR-011 matching rule (full name or full-name alias, exact after normalisation).
			"""
		rationale: "An ADR that names sources the sweep does not read overstates how candidates are corroborated. Docket party lists name lawyers and parties without a registered document's text behind them, so counting them would weaken rule 2 rather than match ADR-011's intent."
		consequences: [
			"Amends ADR-011's list of document-text sources; everything else in ADR-011 stands",
			"candidate_sweep.py is unchanged; its docstring already says CourtListener and grand jury transcripts are not used",
		]
		related: {"ADR-011": true, "ADR-013": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}
}
