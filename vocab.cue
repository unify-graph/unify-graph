// HAND-CURATED
// Vocabulary for Epstein network analysis.
//
// Adapts quicue.ca's #Resource / #Action / #TypeRegistry patterns
// to investigative network modeling. CUE unification errors on this
// vocabulary become investigative leads: dangling references are
// unknown persons, missing evidence is unverified claims, type
// inconsistencies are logical gaps in the network model.
package creeps

import "list"

// ═══════════════════════════════════════════════════════════════
// CORE TYPES
// ═══════════════════════════════════════════════════════════════

// #Cluster — network cluster assignment.
// From the DugganUSA visualization's cluster groupings.
#Cluster: "core" | "financial" | "hedge_fund" | "paypal_mafia" |
	"crypto" | "allegations" | "political" | "cabinet" |
	"legal" | "doj" | "shell" | "academia" | "media" |
	"banking" | "victim" | "intelligence" | "tech" |
	"staff" | "family" | *"unclassified"

// #EntityType — classification tags for entities (struct-as-set).
// Multiple types per entity: {"Person": true, "FinancialEnabler": true}
#EntityType: "Person" | "Organization" | "ShellCompany" | "LawFirm" |
	"FinancialInstitution" | "GovernmentOfficial" | "Politician" |
	"HedgeFund" | "InvestmentFirm" | "ModelingAgency" |
	"CoreNetwork" | "FinancialEnabler" | "LegalProtection" |
	"Allegations" | "Prosecutor" | "Scheduler" | "Recruiter" |
	"Fixer" | "Aircraft" | "Property" | "Foundation" |
	"Victim" | "Witness" | "Informant"

// #EvidenceStrength — how well-sourced is a claim?
#EvidenceStrength: "documentary" | "testimonial" | "circumstantial" |
	"financial_record" | "flight_log" | "court_filing" |
	"text_message" | "email" | "photograph" | *"unverified"

// #DataSource — which system contributed a fact?
#DataSource: "manual" | "dugganusa" | "wikidata" | "propublica" |
	"opensanctions" | "littlesis" | "courtlistener" |
	"opencorporates" | "court_filing" |
	"epstein_archive" | "epstein_exposed" | "rhowardstone" |
	"doj_efta" | "house_oversight" | "grand_jury" |
	"faa" | "sec_edgar" | "senate_finance" | "doj_rescan" | "irs_990" | *"unknown"

// ═══════════════════════════════════════════════════════════════
// ENTITY — the core node type (analogous to quicue.ca #Resource)
// ═══════════════════════════════════════════════════════════════

#Entity: {
	// Identity
	id:   string
	name: string

	// Other names under which this entity appears in sources
	// (former title, maiden name, full legal name). See GLOSSARY "Alias".
	aliases?: [...string]

	// Classification (struct-as-set, like quicue.ca @type)
	"@type": {[#EntityType]: true}

	// Network cluster
	cluster: #Cluster

	// Connections to other entities (struct-as-set).
	// Every key here MUST resolve to a defined entity —
	// unresolvable keys are investigative gaps.
	connections: {[string]: true}

	// Optional: structured connection metadata (confidence, evidence, type).
	// Keys MUST match entries in `connections`.
	connection_details?: {[string]: #ConnectionDetail}

	// Evidence: document IDs supporting this entity's inclusion.
	// Every key MUST resolve to a defined document.
	// Value is `true` (presence only) or an #EvidenceStrength tag.
	evidence: {[string]: true | #EvidenceStrength}

	// Optional: structured metadata
	mention_count?: int & >=0
	role?:          string
	notes?:         string

	// Optional: geographic location
	location?: {
		lat:      number & >=-90 & <=90
		lon:      number & >=-180 & <=180
		address?: string
	}

	// Optional: temporal bounds
	first_appearance?: string // date or year
	last_appearance?:  string

	// Optional: external identifiers for cross-source linking
	external_ids?: {
		wikidata?:        string // e.g., "Q312959"
		opencorporates?:  string
		littlesis?:       string
		opensanctions?:   string
		courtlistener?:   string
		epstein_archive?: string
		epstein_exposed?: string
		rhowardstone?:    string
		faa?:             string // FAA registry N-number, e.g., "N908JE"
		sec_cik?:         string // SEC EDGAR Central Index Key
		ein?:             string // IRS employer identification number (SRC-025)
		fec_candidate?:   #FECCandidateID | [#FECCandidateID, #FECCandidateID, ...#FECCandidateID] // FEC candidate ID, e.g., "P80001571"; a list when one person ran for several offices (fec_ids.cue, fec_review.cue)
		uk_company?:      string // UK Companies House company number, e.g., "00048839" (SRC-028)
		lei?:             =~"^[A-Z0-9]{18}[0-9]{2}$" // GLEIF Legal Entity Identifier (SRC-027)
	}

	// Optional: data provenance — which sources contributed to this entity
	sources?: [...#DataSource]

	// Biographical data (wikidata_bio.cue, generated from Wikidata)
	nationality?:   string
	birth_date?:    #Date
	death_date?:    #Date
	founding_date?: #Date

	// Derived in validate.cue (ADR-007); never hand-set
	documented?: bool

	// Closed (ticket 35): a field not declared above fails cue vet, so a
	// misspelt or invented field in an entity file is caught. Add new fields
	// here first.
}

// FEC candidate ID: office letter (H, S, P), election-year digit, state or
// "00", sequence number. E.g. "P80001571", "S4IL00180".
#FECCandidateID: =~"^[HSP][0-9][A-Z0-9]{2}[0-9]{5}$"

// ISO 8601 date at year, month or day precision: 1955, 1955-10, 1955-10-28
#Date: =~"^[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?$"

// A year or a span of years: 2020, 1995-1997
#Period: =~"^[0-9]{4}(-[0-9]{4})?$"

// ═══════════════════════════════════════════════════════════════
// DOCUMENT — evidence items (EFTA releases, court filings, etc.)
// ═══════════════════════════════════════════════════════════════

#Document: {
	doc_id:      string
	description: string
	doc_type: "efta_release" | "court_filing" | "financial_record" |
		"deposition" | "fbi_report" | "text_message" | "email" |
		"flight_log" | "photograph" | "investment_record" | "report" |
		"grand_jury_transcript" | "grand_jury_exhibit" | "registry_record" | *"unknown"

	// Which entities this document mentions (struct-as-set)
	mentions: {[string]: true}

	// Source metadata
	source?:      string // e.g., "DOJ EFTA Release Feb 2026"
	bates_range?: string // Bates number range
	date?:        #Date

	// Where the document comes from: the court that holds it (grand-jury
	// records), its year, and a direct link to the origin copy.
	court?: string
	year?:  int
	url?:   string

	// Content summary, and open questions about the document
	summary?: string
	notes?:   string

	// Optional: archived copy of the document (e.g., when the origin
	// URL has been taken down)
	mirror?: {
		url?:                 string
		snapshot?:            string // snapshot date or archive ID
		sha256?:              string
		removed_from_origin?: bool
	}
}

// ═══════════════════════════════════════════════════════════════
// CONNECTION DETAIL — structured metadata for individual connections
// ═══════════════════════════════════════════════════════════════

#ConnectionDetail: {
	// How well-supported is this connection?
	confidence: "high" | "medium" | "low" | *"unassessed"

	// What kind of relationship?
	rel_type?: "financial" | "social" | "professional" | "familial" |
		"legal" | "alleged" | "employer" | "client" | "associate"

	// Evidence supporting this specific connection
	evidence?: {[string]: true | #EvidenceStrength}

	// When was this connection active?
	period?: #Period

	notes?: string
}

// ═══════════════════════════════════════════════════════════════
// FINANCIAL FLOW — money movement between entities
// ═══════════════════════════════════════════════════════════════

#Flow: {
	id:          string
	source:      string // entity ID — MUST resolve
	destination: string // entity ID — MUST resolve
	// Who was actually paid, when `destination` is a stand-in entity: a
	// settlement class, a restitution fund, a regulator. Views show this
	// instead of the destination entity.
	paid_to?:    string
	amount:      string // "$158M+", "$4.45M", etc.
	currency:    *"USD" | string

	// Evidence supporting this flow
	evidence: {[string]: true | #EvidenceStrength}

	// Temporal
	date?:   #Date
	period?: #Period

	// Classification
	flow_type: "investment" | "payment" | "donation" | "transfer" |
		"legal_fee" | "settlement" | *"unknown"

	notes?: string
}

// ═══════════════════════════════════════════════════════════════
// EVENT — timeline entries
// ═══════════════════════════════════════════════════════════════

#Event: {
	id:          string
	date:        #Date
	description: string

	// Entities involved (struct-as-set) — MUST resolve
	entities: {[string]: true}

	// Evidence
	evidence: {[string]: true}

	event_type: "arrest" | "indictment" | "trial" | "plea_deal" |
		"death" | "civil_suit" | "investigation" | "political" |
		"financial" | "testimony" | *"other"
}

// ═══════════════════════════════════════════════════════════════
// NETWORK — top-level container (analogous to quicue.ca examples/)
// ═══════════════════════════════════════════════════════════════

#Network: {
	entities:  {[string]~(Name,_): #Entity & {id: Name}}
	documents: {[string]~(ID,_): #Document & {doc_id: ID}}
	flows:     {[string]~(ID,_): #Flow & {id: ID}}
	events:    {[string]~(ID,_): #Event & {id: ID}}
}

// ═══════════════════════════════════════════════════════════════
// UTILITY — helpers
// ═══════════════════════════════════════════════════════════════

// Count struct keys (since len() on structs gives field count)
#CountKeys: {
	_input: {[string]: _}
	count:  len([for k, _ in _input {k}])
}

// Flatten nested lists
#Flatten: {
	_input: [...]
	result: list.FlattenN(_input, 1)
}
