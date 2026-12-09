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
			"rhowardstone_merge.py may emit connection_details overlays at confidence low",
		]
		related: {"ADR-001": true, "ADR-004": true}
		appliesTo: [{"@id": "https://github.com/unify-graph/unify-graph"}]
	}
}
