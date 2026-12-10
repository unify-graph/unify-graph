// Candidates — names from candidate feeds awaiting review (ADR-004, ADR-006,
// ADR-009, ADR-011)
//
// Outside the published graph: package kb never imports or is imported by
// package creeps (ADR-003). Nothing here reaches site/data.
//
// Lifecycle: pending → promoted | rejected | excluded. Rejected and excluded
// records stay so the sweep keeps them suppressed; it re-raises one only when
// it gains a new independent extraction or a new document (ADR-006). The
// sweep implements the first half only: it re-raises on a new extraction
// source; re-raising on a new document is not implemented yet (ticket 17).
//
// extractions vs leads (ADR-009, ADR-011): `extractions` holds sources that
// count toward ADR-004 rule 2: the candidate feed epstein_exposed (slug),
// doc:house_oversight / doc:senate_finance (ID of a registered #Document whose
// own text names the candidate), duggan_usa (an EFTA ID whose DugganUSA
// hit names the candidate), and doc:irs_990 (a registered IRS990-* return
// naming the person as officer, director, trustee or key employee; SRC-025
// raises them as candidates too, never with a public basis, ticket 67).
// `leads` holds non-commercial sources
// (rhowardstone v6, OpenSanctions), used internally only, never counted.
//
// ── Key normalisation (`key`) ─────────────────────────────────────────
// 1. Unicode NFKD, then drop every non-ASCII code point (strips accents).
// 2. Lowercase.
// 3. Replace each run of characters outside [a-z0-9] with a single "_".
// 4. Trim leading and trailing "_".
// Python: re.sub(r"[^a-z0-9]+", "_",
//             unicodedata.normalize("NFKD", s).encode("ascii", "ignore")
//             .decode().lower()).strip("_")
// e.g. "Doug Band" → "doug_band", "José-María O'Neil" → "jose_maria_o_neil".
//
// ── Hashed records (ADR-009, ADR-011) ─────────────────────────────────
// Names are committed in plain text only for human nominations, promoted
// records, and sweep records whose `public_basis` says why the name is
// public: "epstein_exposed_category:<celebrity|politician|royalty>" (the
// source marks a public figure; the sweep demotes anyone whose Exposed bio
// uses victim/minor wording or whom rhowardstone tags victim/minor), or
// "human_verified" (a reviewer verified public self-identification or a
// public role and set it by hand). Every other record is committed only
// under its salted hash: map key = `key` = `key_hash`, no `name`, `leads`,
// counts, `public_basis`, `proposed_connection` or `promoted_as`, and every
// extraction value hashed (a slug is the name; a document ID narrows it).
// A hashed record is never `promoted`: promotion publishes the name, so a
// reviewer first turns it into a plain record.
//
// Protected exclusions (excluded_class "victim_not_self_identified" |
// "minor") are always hashed and their `reason` is the class token.
//
// Hash recipe (all strings UTF-8, digest lowercase hex):
//   key_hash         = "sha256:" + hex(SHA-256(salt + ":" + key))
//   extraction value = "sha256:" + hex(SHA-256(salt + ":" + source + ":" + value))
//   possible_duplicate_of = "sha256:" + hex(SHA-256(salt + ":possible_duplicate_of:" + entity id))
//   kept_apart_from item  = "sha256:" + hex(SHA-256(salt + ":kept_apart_from:" + entity id))
// where `key` is the normalised key above, `source` is the extraction's map
// key and `value` is the source's raw ID/slug.
//
// ── Possible duplicates (ticket 57) ───────────────────────────────────
// The sweep drops a candidate whose name or alias matches an entity's name
// or alias exactly (ADR-004 rule 1). A fuzzy match (e.g. one letter apart)
// is not proof of the same person, so the record stays pending with
// `possible_duplicate_of`: the entity id on a plain record, its hash on a
// hashed one (an entity id narrows the name), the plain id in the local
// file. A reviewer resolves it:
//   - same person, name worth keeping → add it as an alias of the entity
//     (the next sweep then drops the record);
//   - same person, a misspelling → reject it ("spelling variant of <entity
//     id>"); it stays suppressed;
//   - different person → remove possible_duplicate_of and add the entity id
//     to `kept_apart_from` (hashed like the pointer on a hashed record, plain
//     id in the local file). It stays an ordinary candidate, and the sweep
//     never flags it against that entity again.
// The sweep never sets possible_duplicate_of on human,
// promoted, rejected or excluded records. The pointer hash is the same for
// every hashed record flagged against one entity, so it links those records
// to each other (never to a name).
//
// The salt (64 lowercase hex chars, from 32 random bytes, e.g.
// `python3 -c 'import secrets; print(secrets.token_hex(32))'`), the names,
// plain values and counts live in the gitignored .kb/candidates.local.cue, a
// link to the one canonical copy outside the repo (`just names-link`; see
// docs/agents/local-names-file.md):
//
//   package kb
//   _candidatesLocal: {
//       salt: "<64 hex chars>"
//       protected: {"sha256:<hex>": {name: "<plain name>", key: "<key>"}}
//       hashed: {"sha256:<hex>": {name: "<plain name>", key: "<key>",
//           extractions: {<source>: "<plain value>"}, leads?: {...},
//           doc_count?: n, flight_count?: n, possible_duplicate_of?: "<entity id>",
//           kept_apart_from?: ["<entity id>", ...]}}
//   }
//
// When that file is present, CUE recomputes every key_hash and hashed
// extraction value from the salt and fails vet on a mismatch, and
// candidateQueue shows names and ranks by doc_count (local only). Without it,
// the queue shows hashes. Never rotate or lose the salt: the sweep refuses to
// run without it once hashed records exist.
package kb

import (
	"crypto/sha256"
	"encoding/hex"
	"list"
)

#CandidateKey: =~"^[a-z0-9]+(_[a-z0-9]+)*$"
#KeyHash:      =~"^sha256:[0-9a-f]{64}$"

// ADR-004 excluded classes.
#ExcludedClass: "victim_not_self_identified" | "minor" | "redacted" |
	"surname_only_or_unresolvable" | "unconnected_place_or_org" | "contact_list_only"

// Classes whose names must never be committed in plain text (ADR-009).
#ProtectedClasses: ["victim_not_self_identified", "minor"]

// Sources that are leads only (ADR-009) and may never appear in extractions.
#LeadOnlySources: ["rhowardstone_v6", "opensanctions"]

// Why a sweep-raised name may be committed in plain text (ADR-011). The
// category allow-list matches PUBLIC_CATEGORIES in scripts/candidate_sweep.py.
#PublicBasis: "epstein_exposed_category:celebrity" | "epstein_exposed_category:politician" |
	"epstein_exposed_category:royalty" | "human_verified"

#Candidate: {
	key:                    string
	name?:                  string
	status:                 "pending" | "promoted" | "rejected" | "excluded"
	reason?:                string & !=""
	excluded_class?:        #ExcludedClass
	nominated_by:           "sweep" | "human"
	public_basis?:          #PublicBasis
	extractions:            {[string]~(source,_): string}    // source → that source's ID/slug; counts toward ADR-004 rule 2
	leads?:                 {[string]~(source,_): string}    // NC sources: internal only, never counted (ADR-009)
	key_hash?:              #KeyHash
	doc_count?:             int & >=0
	flight_count?:          int & >=0
	proposed_connection?:   {to: string, document?: string}
	promoted_as?:           string                           // entity id once promoted
	possible_duplicate_of?: string                           // entity id the name fuzzy-matches (ticket 57)
	kept_apart_from?:       [...string]                      // entity ids a reviewer ruled out (ticket 57)
	last_seen:              =~"^[0-9]{4}-[0-9]{2}-[0-9]{2}$" // date of last sweep that saw it

	// reason is required unless pending. Hard conflict, so it fails even
	// under `cue vet -c=false`.
	if status != "pending" {
		_reasonPresent: true & (reason != _|_)
	}

	// excluded_class is set exactly when status is "excluded".
	if status == "excluded" {
		_classPresent: true & (excluded_class != _|_)
	}
	if status != "excluded" {
		excluded_class?: _|_
	}

	if status == "promoted" {
		_promotedAs: true & (promoted_as != _|_)
	}

	// Lead-only sources never count as extractions.
	for s, _ in extractions {
		_leadOnly: "\(s)": false & list.Contains(#LeadOnlySources, s)
	}

	_protected: *false | bool
	if excluded_class != _|_ {
		_protected: list.Contains(#ProtectedClasses, excluded_class)
	}

	if _protected {
		_hashRequired: true & (key_hash != _|_)
		reason:        excluded_class
	}
	if key_hash != _|_ {
		key:                    key_hash
		status:                 !="promoted"
		name?:                  _|_
		leads?:                 _|_
		public_basis?:          _|_
		doc_count?:             _|_
		flight_count?:          _|_
		proposed_connection?:   _|_
		promoted_as?:           _|_
		possible_duplicate_of?: #KeyHash
		kept_apart_from?:       [...#KeyHash]
		extractions: [string]: #KeyHash
	}
	if key_hash == _|_ {
		key:                    #CandidateKey
		possible_duplicate_of?: #CandidateKey
		kept_apart_from?:       [...#CandidateKey]
	}
}

// Optional local overlay (gitignored .kb/candidates.local.cue). Empty by
// default so vet/export work without it.
_candidatesLocal: {
	salt:      *"" | =~"^[0-9a-f]{64}$"
	protected: {[#KeyHash]~(h,_): {name: string, key: #CandidateKey}}
	hashed: {
		[#KeyHash]~(h,_): {
			name:                   string
			key:                    #CandidateKey
			extractions:            {[string]: string}
			leads?:                 {[string]: string}
			doc_count?:             int & >=0
			flight_count?:          int & >=0
			possible_duplicate_of?: #CandidateKey
			kept_apart_from?:       [...#CandidateKey]
		}
	}
}

// With the local file present: every local entry must match a committed
// hashed record, and its hashes must recompute from the salt.
_candidatesLocalCheck: {
	for h, p in _candidatesLocal.protected {
		"\(h)": candidates[h].key_hash & h &
			("sha256:" + hex.Encode(sha256.Sum256(_candidatesLocal.salt+":"+p.key)))
	}
	for h, p in _candidatesLocal.hashed {
		"\(h)": {
			key: candidates[h].key_hash & h &
				("sha256:" + hex.Encode(sha256.Sum256(_candidatesLocal.salt+":"+p.key)))
			extractions: {for s, v in p.extractions {
				"\(s)": candidates[h].extractions[s] &
					("sha256:" + hex.Encode(sha256.Sum256(_candidatesLocal.salt+":"+s+":"+v)))
			}}
			if p.possible_duplicate_of != _|_ {
				possible_duplicate_of: candidates[h].possible_duplicate_of &
					("sha256:" + hex.Encode(sha256.Sum256(_candidatesLocal.salt+":possible_duplicate_of:"+p.possible_duplicate_of)))
			}

			// A committed pointer needs its plain id locally, or nobody can review it.
			if candidates[h].possible_duplicate_of != _|_ {
				_dupLocal: true & (p.possible_duplicate_of != _|_)
			}
			if p.kept_apart_from != _|_ {
				kept_apart_from: candidates[h].kept_apart_from & [for e in p.kept_apart_from {
					"sha256:" + hex.Encode(sha256.Sum256(_candidatesLocal.salt+":kept_apart_from:"+e))
				}]
			}
			if candidates[h].kept_apart_from != _|_ {
				_apartLocal: true & (p.kept_apart_from != _|_)
			}
		}
	}
}

// Existence checks that must not fire on the bare #Candidate definition
// (where every optional field is absent) are applied per record here.
candidates: [string]~(K,_): {
	let C = self
	#Candidate
	key: K
	if C.key_hash == _|_ {
		_namePresent: true & (C.name != _|_)
	}

	// A plain sweep-raised name must say why it may be public (ADR-011).
	if C.key_hash == _|_ && C.nominated_by == "sweep" {
		_basisPresent: true & (C.public_basis != _|_)
	}
}
// Records. Written by scripts/candidate_sweep.py (ticket 17): sorted by key,
// one record per line. Human nominations (ADR-008: Ted Waitt, Doug Band,
// Hillary Clinton, Tova Noel, from House Oversight transcripts) and promoted
// records live here too; the sweep fills extractions, leads and counts on
// human nominations but never changes their status, and changes only
// last_seen on promoted records. Review decisions are made by editing a
// record in place (status, reason, excluded_class, nominated_by: "human";
// to publish a hashed name, replace the record with a plain one carrying
// public_basis: "human_verified"); the sweep keeps every non-pending and
// every human record, and rewrites only pending sweep records.
// BEGIN GENERATED by scripts/candidate_sweep.py
candidates: {
	abdullah_bin_zayed_al_nahyan: {name: "Abdullah bin Zayed Al Nahyan", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA00212536", epstein_exposed: "abdullah-bin-zayed"}, doc_count: 59, flight_count: 0, last_seen: "2026-12-09"}

	adam_perry_lang: {name: "Adam Perry Lang", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00074704", epstein_exposed: "adam-perry-lang"}, leads: {rhowardstone_v6: "adam-perrylang"}, doc_count: 53, flight_count: 96, last_seen: "2026-12-09"}

	adam_schiff: {name: "Adam Schiff", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "adam-schiff"}, leads: {rhowardstone_v6: "adam-schiff"}, doc_count: 132, flight_count: 0, last_seen: "2026-12-09"}

	al_gore: {name: "Al Gore", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00090348", epstein_exposed: "al-gore"}, leads: {rhowardstone_v6: "al-gore"}, doc_count: 564, flight_count: 0, last_seen: "2026-12-09"}

	alastair_campbell: {name: "Alastair Campbell", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01812287", epstein_exposed: "alastair-campbell"}, leads: {rhowardstone_v6: "alastair-campbell"}, doc_count: 29, flight_count: 0, last_seen: "2026-12-09"}

	albert_bryan_jr: {name: "Albert Bryan Jr.", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00128750", epstein_exposed: "albert-bryan"}, leads: {rhowardstone_v6: "albert-bryan"}, doc_count: 111, flight_count: 0, last_seen: "2026-12-09"}

	alec_baldwin: {name: "Alec Baldwin", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00030499", epstein_exposed: "alec-baldwin"}, leads: {rhowardstone_v6: "alec-baldwin"}, doc_count: 190, flight_count: 0, last_seen: "2026-12-09"}

	alex_jones: {name: "Alex Jones", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00160200", epstein_exposed: "alex-jones"}, doc_count: 35, flight_count: 0, last_seen: "2026-12-09"}

	alexandria_ocasio_cortez: {name: "Alexandria Ocasio-Cortez", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "alexandria-ocasio-cortez"}, doc_count: 30, flight_count: 0, last_seen: "2026-12-09"}

	ali_wentworth: {name: "Ali Wentworth", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01801477", epstein_exposed: "ali-wentworth"}, doc_count: 25, flight_count: 0, last_seen: "2026-12-09"}

	alicia_barnes: {name: "Alicia Barnes", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00296141", epstein_exposed: "alicia-barnes"}, doc_count: 195, flight_count: 0, last_seen: "2026-12-09"}

	aly_raisman: {name: "Aly Raisman", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "aly-raisman"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	alyssa_milano: {name: "Alyssa Milano", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "alyssa-milano"}, doc_count: 2, flight_count: 0, last_seen: "2026-12-09"}

	amy_schumer: {name: "Amy Schumer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01795874", epstein_exposed: "amy-schumer"}, doc_count: 24, flight_count: 0, last_seen: "2026-12-09"}

	ana_obregon: {name: "Ana Obregón", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00265909", epstein_exposed: "ana-obregon"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	andres_pastrana: {name: "Andres Pastrana", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00129169", epstein_exposed: "andres-pastrana"}, leads: {rhowardstone_v6: "andrs-pastrana-arango"}, doc_count: 47, flight_count: 2, last_seen: "2026-12-09"}

	andres_serrano: {name: "Andres Serrano", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00001350", epstein_exposed: "andres-serrano"}, leads: {rhowardstone_v6: "andres-serrano"}, doc_count: 452, flight_count: 0, last_seen: "2026-12-09"}

	andrew_cuomo: {name: "Andrew Cuomo", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00011096", epstein_exposed: "andrew-cuomo"}, leads: {rhowardstone_v6: "andrew-cuomo"}, doc_count: 139, flight_count: 0, last_seen: "2026-12-09"}

	andrew_jarecki: {name: "Andrew Jarecki", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02187504", epstein_exposed: "andrew-jarecki"}, doc_count: 31, flight_count: 0, last_seen: "2026-12-09"}

	andrew_stein: {name: "Andrew Stein", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00174138", epstein_exposed: "andrew-stein"}, leads: {rhowardstone_v6: "andrew-stein"}, doc_count: 67, flight_count: 0, last_seen: "2026-12-09"}

	andy_biggs: {name: "Andy Biggs", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:house_oversight": "HOC-groff-2026-06-09", epstein_exposed: "andy-biggs"}, leads: {rhowardstone_v6: "andy-biggs"}, doc_count: 14, flight_count: 0, last_seen: "2026-12-09"}

	anthony_scaramucci: {name: "Anthony Scaramucci", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00296095", epstein_exposed: "anthony-scaramucci"}, leads: {rhowardstone_v6: "anthony-scaramucci"}, doc_count: 83, flight_count: 0, last_seen: "2026-12-09"}

	antony_blinken: {name: "Antony Blinken", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00030008", epstein_exposed: "antony-blinken"}, doc_count: 14, flight_count: 0, last_seen: "2026-12-09"}

	ariane_de_rothschild: {name: "Ariane de Rothschild", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00284935", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "ariane-de-rothschild"}, leads: {rhowardstone_v6: "ariane-de-rothschild"}, doc_count: 4696, flight_count: 0, promoted_as: "ariane_de_rothschild", last_seen: "2026-12-09"}

	barbara_walters: {name: "Barbara Walters", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00354430", epstein_exposed: "barbara-walters"}, leads: {rhowardstone_v6: "barbara-walters"}, doc_count: 148, flight_count: 0, last_seen: "2026-12-09"}

	barbra_streisand: {name: "Barbra Streisand", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01791438", epstein_exposed: "barbra-streisand"}, leads: {rhowardstone_v6: "barbra-streisand"}, doc_count: 66, flight_count: 0, last_seen: "2026-12-09"}

	barry_josephson: {name: "Barry Josephson", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00217288", epstein_exposed: "barry-josephson"}, leads: {rhowardstone_v6: "barry-josephson"}, doc_count: 1917, flight_count: 0, last_seen: "2026-12-09"}

	bebe_avdiu: {name: "Bebe Avdiu", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00270573", "doc:house_oversight": "HOC-indyke-2026-03-19", epstein_exposed: "bebe-avdiu"}, doc_count: 4840, flight_count: 0, promoted_as: "bebe_avdiu", last_seen: "2026-12-09"}

	bella_klein: {name: "Bella Klein", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-kahn-2026-03-11", epstein_exposed: "bella-klein"}, leads: {rhowardstone_v6: "bella-klein"}, doc_count: 26158, flight_count: 0, promoted_as: "bella_klein", last_seen: "2026-12-09"}

	ben_stiller: {name: "Ben Stiller", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00251705", epstein_exposed: "ben-stiller"}, leads: {rhowardstone_v6: "ben-stiller"}, doc_count: 47, flight_count: 0, last_seen: "2026-12-09"}

	benjamin_netanyahu: {name: "Benjamin Netanyahu", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032518", "doc:house_oversight": "HOC-majority-report-2026-11-10", epstein_exposed: "benjamin-netanyahu"}, doc_count: 895, flight_count: 0, last_seen: "2026-12-09"}

	bob_crowe: {name: "Bob Crowe", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00285143", epstein_exposed: "bob-crowe"}, doc_count: 206, flight_count: 0, last_seen: "2026-12-09"}

	bobby_slayton: {name: "Bobby Slayton", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00284739", epstein_exposed: "bobby-slayton"}, doc_count: 860, flight_count: 0, last_seen: "2026-12-09"}

	brian_vickers: {name: "Brian Vickers", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00155561", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "brian-vickers"}, leads: {rhowardstone_v6: "brian-vickers"}, doc_count: 320, flight_count: 0, last_seen: "2026-12-09"}

	brice_gordon: {name: "Brice Gordon", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00082267", duggan_usa: "EFTA01943222", epstein_exposed: "brice-gordon"}, leads: {rhowardstone_v6: "brice-gordon"}, doc_count: 14917, flight_count: 0, promoted_as: "brice_gordon", last_seen: "2026-12-09"}

	bruce_springsteen: {name: "Bruce Springsteen", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00008120", epstein_exposed: "bruce-springsteen"}, leads: {rhowardstone_v6: "bruce-springsteen"}, doc_count: 309, flight_count: 0, last_seen: "2026-12-09"}

	bruce_willis: {name: "Bruce Willis", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00075877", epstein_exposed: "bruce-willis"}, leads: {rhowardstone_v6: "bruce-willis"}, doc_count: 27, flight_count: 0, last_seen: "2026-12-09"}

	bruno_le_maire: {name: "Bruno Le Maire", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01754782", epstein_exposed: "bruno-le-maire"}, doc_count: 57, flight_count: 0, last_seen: "2026-12-09"}

	burt_minkoff: {name: "Burt Minkoff", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "burt-minkoff"}, leads: {rhowardstone_v6: "burt-minkoff"}, doc_count: 2, flight_count: 0, last_seen: "2026-12-09"}

	cameron_diaz: {name: "Cameron Diaz", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00205246", epstein_exposed: "cameron-diaz"}, leads: {rhowardstone_v6: "cameron-diaz"}, doc_count: 193, flight_count: 0, last_seen: "2026-12-09"}

	carla_bruni: {name: "Carla Bruni", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01797939", epstein_exposed: "carla-bruni"}, leads: {rhowardstone_v6: "carla-bruni"}, doc_count: 30, flight_count: 0, last_seen: "2026-12-09"}

	carly_simon: {name: "Carly Simon", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "carly-simon"}, leads: {rhowardstone_v6: "carly-simon"}, doc_count: 12, flight_count: 0, last_seen: "2026-12-09"}

	carol_alt: {name: "Carol Alt", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01929350", epstein_exposed: "carol-alt"}, leads: {rhowardstone_v6: "carol-alt"}, doc_count: 4, flight_count: 0, last_seen: "2026-12-09"}

	carole_radziwill: {name: "Carole Radziwill", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00159388", epstein_exposed: "carole-radziwill"}, doc_count: 4, flight_count: 0, last_seen: "2026-12-09"}

	cate_blanchett: {name: "Cate Blanchett", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01385427", epstein_exposed: "cate-blanchett"}, leads: {rhowardstone_v6: "cate-blanchett"}, doc_count: 64, flight_count: 0, last_seen: "2026-12-09"}

	cecile_de_jongh: {name: "Cecile de Jongh", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-kahn-2026-03-11", epstein_exposed: "cecile-de-jongh"}, leads: {rhowardstone_v6: "cecile-de-jongh"}, doc_count: 8725, flight_count: 0, promoted_as: "cecile_de_jongh", last_seen: "2026-12-09"}

	charlie_albright: {name: "Charlie Albright", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00285314", epstein_exposed: "charlie-albright"}, doc_count: 247, flight_count: 0, last_seen: "2026-12-09"}

	charlie_crist: {name: "Charlie Crist", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01735568", epstein_exposed: "charlie-crist"}, doc_count: 41, flight_count: 0, last_seen: "2026-12-09"}

	chelsea_handler: {name: "Chelsea Handler", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01164491", epstein_exposed: "chelsea-handler"}, leads: {rhowardstone_v6: "chelsea-handler"}, doc_count: 22, flight_count: 0, last_seen: "2026-12-09"}

	chris_dodd: {name: "Chris Dodd", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00067339", epstein_exposed: "chris-dodd"}, leads: {rhowardstone_v6: "chris-dodd"}, doc_count: 34, flight_count: 0, last_seen: "2026-12-09"}

	chris_tucker: {name: "Chris Tucker", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00090339", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "chris-tucker"}, leads: {rhowardstone_v6: "chris-tucker"}, doc_count: 254, flight_count: 11, last_seen: "2026-12-09"}

	christie_brinkley: {name: "Christie Brinkley", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01802274", epstein_exposed: "christie-brinkley"}, leads: {rhowardstone_v6: "christie-brinkley"}, doc_count: 97, flight_count: 0, last_seen: "2026-12-09"}

	chuck_schumer: {name: "Chuck Schumer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00026723", epstein_exposed: "chuck-schumer"}, doc_count: 116, flight_count: 0, last_seen: "2026-12-09"}

	cindy_crawford: {name: "Cindy Crawford", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "cindy-crawford"}, leads: {rhowardstone_v6: "cindy-crawford"}, doc_count: 17, flight_count: 0, last_seen: "2026-12-09"}

	claudia_schiffer: {name: "Claudia Schiffer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "claudia-schiffer"}, leads: {rhowardstone_v6: "claudia-schiffer"}, doc_count: 4, flight_count: 0, last_seen: "2026-12-09"}

	cory_booker: {name: "Cory Booker", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "cory-booker"}, doc_count: 78, flight_count: 0, last_seen: "2026-12-09"}

	courtney_love: {name: "Courtney Love", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00189988", epstein_exposed: "courtney-love"}, leads: {rhowardstone_v6: "courtney-love"}, doc_count: 41, flight_count: 0, last_seen: "2026-12-09"}

	crown_princess_mette_marit: {name: "Crown Princess Mette-Marit", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA00147946", epstein_exposed: "crown-princess-mette-marit"}, leads: {rhowardstone_v6: "mette-marit-tjessem-hiby"}, doc_count: 44, flight_count: 0, last_seen: "2026-12-09"}

	dan_goldman: {name: "Dan Goldman", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "dan-goldman"}, doc_count: 4, flight_count: 0, last_seen: "2026-12-09"}

	dan_quayle: {name: "Dan Quayle", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00020462", epstein_exposed: "dan-quayle"}, doc_count: 39, flight_count: 0, last_seen: "2026-12-09"}

	dana_rohrabacher: {name: "Dana Rohrabacher", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00173837", epstein_exposed: "dana-rohrabacher"}, doc_count: 5, flight_count: 0, last_seen: "2026-12-09"}

	david_bowie: {name: "David Bowie", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01851546", epstein_exposed: "david-bowie"}, leads: {rhowardstone_v6: "david-bowie"}, doc_count: 44, flight_count: 0, last_seen: "2026-12-09"}

	david_gergen: {name: "David Gergen", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00285041", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "david-gergen"}, doc_count: 1101, flight_count: 0, last_seen: "2026-12-09"}

	david_mitchell: {name: "David Mitchell", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00016876", "doc:house_oversight": "HOC-groff-2026-06-09", epstein_exposed: "david-mitchell"}, leads: {rhowardstone_v6: "david-mitchell"}, doc_count: 9623, flight_count: 0, promoted_as: "david_mitchell", last_seen: "2026-12-09"}

	dawn_henry: {name: "Dawn Henry", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00129018", epstein_exposed: "dawn-henry"}, doc_count: 548, flight_count: 0, last_seen: "2026-12-09"}

	debra_black: {name: "Debra Black", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00002012", "doc:house_oversight": "HOC-black-2026-06-26", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "debra-black"}, doc_count: 466, flight_count: 0, promoted_as: "debra_black", last_seen: "2026-12-09"}

	deepak_chopra: {name: "Deepak Chopra", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00008220", "doc:house_oversight": "HOC-black-2026-06-26", epstein_exposed: "deepak-chopra"}, leads: {rhowardstone_v6: "deepak-chopra"}, doc_count: 3749, flight_count: 0, promoted_as: "deepak_chopra", last_seen: "2026-12-09"}

	demi_moore: {name: "Demi Moore", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00307636", epstein_exposed: "demi-moore"}, leads: {rhowardstone_v6: "demi-moore"}, doc_count: 126, flight_count: 0, last_seen: "2026-12-09"}

	diana_ross: {name: "Diana Ross", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00356147", epstein_exposed: "diana-ross"}, leads: {rhowardstone_v6: "diana-ross"}, doc_count: 43, flight_count: 0, possible_duplicate_of: "adriana_ross", last_seen: "2026-12-09"}

	dick_cavett: {name: "Dick Cavett", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00300078", "doc:house_oversight": "HOC-black-2026-06-26", epstein_exposed: "dick-cavett"}, leads: {rhowardstone_v6: "dick-cavett"}, doc_count: 913, flight_count: 0, last_seen: "2026-12-09"}

	dick_cheney: {name: "Dick Cheney", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01950038", epstein_exposed: "dick-cheney"}, doc_count: 299, flight_count: 0, last_seen: "2026-12-09"}

	donna_air: {name: "Donna Air", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00430605", epstein_exposed: "donna-air"}, doc_count: 300, flight_count: 0, last_seen: "2026-12-09"}

	doug_band: {name: "Doug Band", status: "pending", nominated_by: "human", extractions: {"doc:doj_ocr": "EFTA00011434", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "doug-band"}, leads: {rhowardstone_v6: "doug-band"}, doc_count: 217, flight_count: 27, last_seen: "2026-12-09"}

	dr_mehmet_oz: {name: "Dr. Mehmet Oz", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00163340", "doc:house_oversight": "HOC-bill-clinton-2026-02-27", epstein_exposed: "mehmet-oz"}, leads: {rhowardstone_v6: "mehmet-oz"}, doc_count: 18, flight_count: 0, last_seen: "2026-12-09"}

	dustin_hoffman: {name: "Dustin Hoffman", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02229868", epstein_exposed: "dustin-hoffman"}, leads: {rhowardstone_v6: "dustin-hoffman"}, doc_count: 107, flight_count: 0, last_seen: "2026-12-09"}

	ed_tuttle: {name: "Ed Tuttle", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01313583", epstein_exposed: "ed-tuttle"}, leads: {rhowardstone_v6: "edward-tuttle"}, doc_count: 48, flight_count: 9, last_seen: "2026-12-09"}

	ehud_olmert: {name: "Ehud Olmert", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01954918", epstein_exposed: "ehud-olmert"}, leads: {rhowardstone_v6: "ehud-olmert"}, doc_count: 141, flight_count: 0, last_seen: "2026-12-09"}

	eileen_alexanderson: {name: "Eileen Alexanderson", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "eileen-alexanderson"}, doc_count: 6933, flight_count: 0, promoted_as: "eileen_alexanderson", last_seen: "2026-12-09"}

	eliot_spitzer: {name: "Eliot Spitzer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00010724", epstein_exposed: "eliot-spitzer"}, doc_count: 184, flight_count: 0, last_seen: "2026-12-09"}

	elizabeth_hurley: {name: "Elizabeth Hurley", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02188364", epstein_exposed: "liz-hurley"}, leads: {rhowardstone_v6: "liz-hurley"}, doc_count: 8, flight_count: 0, last_seen: "2026-12-09"}

	elle_macpherson: {name: "Elle Macpherson", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01813733", epstein_exposed: "elle-macpherson"}, leads: {rhowardstone_v6: "elle-macpherson"}, doc_count: 6, flight_count: 0, last_seen: "2026-12-09"}

	emad_hanna: {name: "Emad Hanna", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00082414", "doc:house_oversight": "HOC-groff-2026-06-09", epstein_exposed: "emad-hanna"}, leads: {rhowardstone_v6: "emad-hanna"}, doc_count: 5254, flight_count: 0, promoted_as: "emad_hanna", last_seen: "2026-12-09"}

	faith_kates: {name: "Faith Kates", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-groff-2026-06-09", epstein_exposed: "faith-kates"}, leads: {rhowardstone_v6: "faith-kates"}, doc_count: 6497, flight_count: 0, promoted_as: "faith_kates", last_seen: "2026-12-09"}

	felicia_taylor: {name: "Felicia Taylor", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00678845", epstein_exposed: "felicia-taylor"}, leads: {rhowardstone_v6: "felicia-taylor"}, doc_count: 408, flight_count: 3, last_seen: "2026-12-09"}

	forrest_sawyer: {name: "Forrest Sawyer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00207251", epstein_exposed: "forest-sawyer"}, leads: {rhowardstone_v6: "forest-sawyer"}, doc_count: 8, flight_count: 1, last_seen: "2026-12-09"}

	frederic_fekkai: {name: "Frederic Fekkai", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00284747", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "frederic-fekkai"}, leads: {rhowardstone_v6: "frederic-fekkai"}, doc_count: 1530, flight_count: 3, last_seen: "2026-12-09"}

	gavin_newsom: {name: "Gavin Newsom", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032556", epstein_exposed: "gavin-newsom"}, doc_count: 46, flight_count: 0, last_seen: "2026-12-09"}

	gayle_smith: {name: "Gayle Smith", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "gayle-smith"}, doc_count: 5, flight_count: 7, last_seen: "2026-12-09"}

	george_clooney: {name: "George Clooney", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00669148", epstein_exposed: "george-clooney"}, leads: {rhowardstone_v6: "george-clooney"}, doc_count: 131, flight_count: 0, last_seen: "2026-12-09"}

	george_h_w_bush: {name: "George H.W. Bush", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00020787", epstein_exposed: "george-hw-bush"}, leads: {rhowardstone_v6: "george-hw-bush"}, doc_count: 267, flight_count: 0, last_seen: "2026-12-09"}

	greg_norman: {name: "Greg Norman", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01728348", epstein_exposed: "greg-norman"}, leads: {rhowardstone_v6: "greg-norman"}, doc_count: 31, flight_count: 0, last_seen: "2026-12-09"}

	griffin_dunne: {name: "Griffin Dunne", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02190499", epstein_exposed: "griffin-dunne"}, leads: {rhowardstone_v6: "griffin-dunne"}, doc_count: 2, flight_count: 0, last_seen: "2026-12-09"}

	hardeep_singh_puri: {name: "Hardeep Singh Puri", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00332336", epstein_exposed: "hardeep-singh-puri"}, leads: {rhowardstone_v6: "hardeep-singh-puri"}, doc_count: 190, flight_count: 0, last_seen: "2026-12-09"}

	harry_beller: {name: "Harry Beller", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-groff-2026-06-09", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "harry-beller"}, leads: {rhowardstone_v6: "harry-beller"}, doc_count: 10514, flight_count: 0, promoted_as: "harry_beller", last_seen: "2026-12-09"}

	helena_bonham_carter: {name: "Helena Bonham Carter", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00305699", epstein_exposed: "helena-bonham-carter"}, leads: {rhowardstone_v6: "helena-bonham-carter"}, doc_count: 43, flight_count: 0, last_seen: "2026-12-09"}

	helena_christensen: {name: "Helena Christensen", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00013635", epstein_exposed: "helena-christensen"}, leads: {rhowardstone_v6: "helena-christensen"}, doc_count: 9, flight_count: 0, last_seen: "2026-12-09"}

	henry_kissinger: {name: "Henry Kissinger", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00067074", epstein_exposed: "henry-kissinger"}, leads: {rhowardstone_v6: "henry-kissinger"}, doc_count: 329, flight_count: 0, last_seen: "2026-12-09"}

	hillary_clinton: {name: "Hillary Clinton", status: "pending", nominated_by: "human", extractions: {"doc:doj_ocr": "EFTA00010819", "doc:house_oversight": "HOC-band-2026-06-30", "doc:irs_990": "IRS990-311580204-202412", epstein_exposed: "hillary-clinton"}, doc_count: 1553, flight_count: 0, last_seen: "2026-12-09"}

	ira_magaziner: {name: "Ira Magaziner", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00207251", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "ira-magaziner"}, leads: {rhowardstone_v6: "ira-magaziner"}, doc_count: 26, flight_count: 6, last_seen: "2026-12-09"}

	itzhak_perlman: {name: "Itzhak Perlman", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00096559", epstein_exposed: "itzhak-perlman"}, leads: {rhowardstone_v6: "itzhak-perlman"}, doc_count: 94, flight_count: 3, last_seen: "2026-12-09"}

	ivanka_trump: {name: "Ivanka Trump", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00010819", epstein_exposed: "ivanka-trump"}, leads: {rhowardstone_v6: "ivanka-trump"}, doc_count: 328, flight_count: 0, last_seen: "2026-12-09"}

	jack_goldberger: {name: "Jack Goldberger", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00001946", "doc:house_oversight": "HOC-groff-2026-06-09", epstein_exposed: "mr-jack-goldberger"}, leads: {rhowardstone_v6: "mr-jack-goldberger"}, doc_count: 4006, flight_count: 0, promoted_as: "jack_goldberger", last_seen: "2026-12-09"}

	jack_lang: {name: "Jack Lang", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00284910", epstein_exposed: "jack-lang"}, leads: {rhowardstone_v6: "jack-lang"}, doc_count: 842, flight_count: 0, last_seen: "2026-12-09"}

	james_comer: {name: "James Comer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00161527", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "james-comer"}, doc_count: 81, flight_count: 0, possible_duplicate_of: "james_comey", last_seen: "2026-12-09"}

	james_palumbo: {name: "James Palumbo", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01798039", epstein_exposed: "james-palumbo"}, doc_count: 80, flight_count: 0, last_seen: "2026-12-09"}

	jamie_dimon: {name: "Jamie Dimon", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-staley-2026-07-24", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "jamie-dimon"}, leads: {rhowardstone_v6: "jamie-dimon"}, doc_count: 320, flight_count: 0, promoted_as: "jamie_dimon", last_seen: "2026-12-09"}

	jamie_foxx: {name: "Jamie Foxx", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02590862", epstein_exposed: "jamie-foxx"}, leads: {rhowardstone_v6: "jamie-foxx"}, doc_count: 48, flight_count: 0, last_seen: "2026-12-09"}

	jamie_raskin: {name: "Jamie Raskin", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00161538", "doc:house_oversight": "HOC-majority-report-2026-11-10", epstein_exposed: "jamie-raskin"}, leads: {rhowardstone_v6: "jamie-raskin"}, doc_count: 24, flight_count: 0, last_seen: "2026-12-09"}

	janice_dickinson: {name: "Janice Dickinson", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "janice-dickinson"}, leads: {rhowardstone_v6: "janice-dickinson"}, doc_count: 8, flight_count: 0, last_seen: "2026-12-09"}

	janis_hartley: {name: "Janis Hartley", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01806612", epstein_exposed: "janis-hartley"}, doc_count: 40, flight_count: 0, last_seen: "2026-12-09"}

	jd_vance: {name: "JD Vance", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01649361", epstein_exposed: "jd-vance"}, leads: {rhowardstone_v6: "jd-vance"}, doc_count: 27, flight_count: 0, last_seen: "2026-12-09"}

	jean_marie_le_pen: {name: "Jean-Marie Le Pen", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "jean-marie-le-pen"}, leads: {rhowardstone_v6: "jean-marie-le-pen"}, doc_count: 5, flight_count: 0, last_seen: "2026-12-09"}

	jean_pierre_oriol: {name: "Jean-Pierre Oriol", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00285357", epstein_exposed: "jean-pierre-oriol"}, doc_count: 288, flight_count: 0, last_seen: "2026-12-09"}

	jeb_bush: {name: "Jeb Bush", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00257787", epstein_exposed: "jeb-bush"}, doc_count: 72, flight_count: 0, last_seen: "2026-12-09"}

	jeff_koons: {name: "Jeff Koons", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00347515", epstein_exposed: "jeff-koons"}, leads: {rhowardstone_v6: "jeff-koons"}, doc_count: 556, flight_count: 0, last_seen: "2026-12-09"}

	jeff_sessions: {name: "Jeff Sessions", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00010542", "doc:house_oversight": "HOC-hillary-clinton-2026-02-26", epstein_exposed: "jeff-sessions"}, doc_count: 181, flight_count: 0, last_seen: "2026-12-09"}

	jens_stoltenberg: {name: "Jens Stoltenberg", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00020520", epstein_exposed: "jens-stoltenberg"}, doc_count: 15, flight_count: 0, last_seen: "2026-12-09"}

	jill_biden: {name: "Jill Biden", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00162740", epstein_exposed: "jill-biden"}, doc_count: 10, flight_count: 0, last_seen: "2026-12-09"}

	jimmy_buffett: {name: "Jimmy Buffett", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01660434", "doc:house_oversight": "HOC-bill-clinton-2026-02-27", epstein_exposed: "jimmy-buffett"}, leads: {rhowardstone_v6: "jimmy-buffett"}, doc_count: 34, flight_count: 0, last_seen: "2026-12-09"}

	joan_rivers: {name: "Joan Rivers", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00336331", epstein_exposed: "joan-rivers"}, leads: {rhowardstone_v6: "joan-rivers"}, doc_count: 39, flight_count: 0, last_seen: "2026-12-09"}

	joe_biden: {name: "Joe Biden", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00011039", "doc:house_oversight": "HOC-hillary-clinton-2026-02-26", epstein_exposed: "joe-biden"}, leads: {rhowardstone_v6: "joe-biden"}, doc_count: 613, flight_count: 0, last_seen: "2026-12-09"}

	joel_klein: {name: "Joel Klein", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00284747", epstein_exposed: "joel-klein"}, doc_count: 501, flight_count: 0, last_seen: "2026-12-09"}

	john_bolton: {name: "John Bolton", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01600384", epstein_exposed: "john-bolton"}, doc_count: 242, flight_count: 0, last_seen: "2026-12-09"}

	john_cleese: {name: "John Cleese", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02083502", epstein_exposed: "john-cleese"}, leads: {rhowardstone_v6: "john-cleese"}, doc_count: 14, flight_count: 0, last_seen: "2026-12-09"}

	john_de_jongh: {name: "John de Jongh", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00129035", "doc:house_oversight": "HOC-kahn-2026-03-11", epstein_exposed: "john-de-jongh"}, leads: {rhowardstone_v6: "john-de-jongh"}, doc_count: 61, flight_count: 0, last_seen: "2026-12-09"}

	john_duffy: {name: "John Duffy", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-staley-2026-07-24", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "john-duffy"}, leads: {rhowardstone_v6: "john-duffy"}, doc_count: 233, flight_count: 0, promoted_as: "john_duffy", last_seen: "2026-12-09"}

	john_glenn: {name: "John Glenn", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00150322", "doc:house_oversight": "HOC-bill-clinton-2026-02-27", epstein_exposed: "john-glenn"}, leads: {rhowardstone_v6: "john-glenn"}, doc_count: 16, flight_count: 1, last_seen: "2026-12-09"}

	john_kerry: {name: "John Kerry", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032518", epstein_exposed: "john-kerry"}, leads: {rhowardstone_v6: "john-kerry"}, doc_count: 688, flight_count: 0, last_seen: "2026-12-09"}

	john_phelan: {name: "John Phelan", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:house_oversight": "HOC-bondi-2026-05-29", epstein_exposed: "john-phelan"}, leads: {rhowardstone_v6: "john-phelan"}, doc_count: 1, flight_count: 0, last_seen: "2026-12-09"}

	jools_holland: {name: "Jools Holland", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "jools-holland"}, leads: {rhowardstone_v6: "jools-holland"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	jose_maria_aznar: {name: "Jose Maria Aznar", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA02332779", epstein_exposed: "jose-maria-aznar"}, leads: {rhowardstone_v6: "jose-maria-aznar"}, doc_count: 10, flight_count: 0, last_seen: "2026-12-09"}

	juleanna_glover: {name: "Juleanna Glover", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00285492", epstein_exposed: "juleanna-glover"}, doc_count: 189, flight_count: 0, last_seen: "2026-12-09"}

	julie_taymor: {name: "Julie Taymor", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00023550", epstein_exposed: "julie-taymor"}, doc_count: 311, flight_count: 0, last_seen: "2026-12-09"}

	kamala_harris: {name: "Kamala Harris", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032410", epstein_exposed: "kamala-harris"}, leads: {rhowardstone_v6: "kamala-harris"}, doc_count: 70, flight_count: 0, last_seen: "2026-12-09"}

	karen_duffy: {name: "Karen Duffy", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02407603", epstein_exposed: "karen-duffy"}, leads: {rhowardstone_v6: "karen-duffy"}, doc_count: 1, flight_count: 0, last_seen: "2026-12-09"}

	karim_wade: {name: "Karim Wade", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00285143", epstein_exposed: "karim-wade"}, doc_count: 718, flight_count: 0, last_seen: "2026-12-09"}

	karl_rove: {name: "Karl Rove", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA02003998", epstein_exposed: "karl-rove"}, doc_count: 96, flight_count: 0, last_seen: "2026-12-09"}

	katarina_witt: {name: "Katarina Witt", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "katarina-witt"}, leads: {rhowardstone_v6: "katarina-witt"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	katrina_vanden_heuvel: {name: "Katrina vanden Heuvel", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "katrina-vanden-heuvel"}, leads: {rhowardstone_v6: "katrina-vanden-heuvel"}, doc_count: 35, flight_count: 0, last_seen: "2026-12-09"}

	keir_starmer: {name: "Keir Starmer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01652521", epstein_exposed: "keir-starmer"}, doc_count: 27, flight_count: 0, last_seen: "2026-12-09"}

	keith_ellison: {name: "Keith Ellison", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00037104", epstein_exposed: "keith-ellison"}, doc_count: 13, flight_count: 0, last_seen: "2026-12-09"}

	kellyanne_conway: {name: "Kellyanne Conway", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "kellyanne-conway"}, leads: {rhowardstone_v6: "kellyanne-conway"}, doc_count: 200, flight_count: 0, last_seen: "2026-12-09"}

	kenneth_c_jenne_ii: {name: "Kenneth C. Jenne II", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "kenneth-c-jenne-ii"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	kevin_rudd: {name: "Kevin Rudd", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00084224", epstein_exposed: "kevin-rudd"}, leads: {rhowardstone_v6: "kevin-rudd"}, doc_count: 205, flight_count: 0, last_seen: "2026-12-09"}

	kjell_magne_bondevik: {name: "Kjell Magne Bondevik", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00284793", epstein_exposed: "kjell-magne-bondevik"}, doc_count: 87, flight_count: 0, last_seen: "2026-12-09"}

	larry_visoski: {name: "Larry Visoski", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "larry-visoski"}, leads: {rhowardstone_v6: "larry-visoski"}, doc_count: 27747, flight_count: 158, promoted_as: "larry_visoski", last_seen: "2026-12-09"}

	lea_black: {name: "Lea Black", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00768286", epstein_exposed: "lea-black"}, doc_count: 28, flight_count: 0, last_seen: "2026-12-09"}

	lenny_kravitz: {name: "Lenny Kravitz", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01334074", epstein_exposed: "lenny-kravitz"}, leads: {rhowardstone_v6: "lenny-kravitz"}, doc_count: 24, flight_count: 0, last_seen: "2026-12-09"}

	leonardo_dicaprio: {name: "Leonardo DiCaprio", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01235109", epstein_exposed: "leonardo-dicaprio"}, leads: {rhowardstone_v6: "leonardo-dicaprio"}, doc_count: 134, flight_count: 0, last_seen: "2026-12-09"}

	linda_evangelista: {name: "Linda Evangelista", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01480951", epstein_exposed: "linda-evangelista"}, leads: {rhowardstone_v6: "linda-evangelista"}, doc_count: 26, flight_count: 0, last_seen: "2026-12-09"}

	linda_purl: {name: "Linda Purl", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "linda-purl"}, leads: {rhowardstone_v6: "linda-purl"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	lindsey_graham: {name: "Lindsey Graham", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "lindsey-graham"}, doc_count: 184, flight_count: 0, last_seen: "2026-12-09"}

	lisa_emelia_svensson: {name: "Lisa Emelia Svensson", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00286932", epstein_exposed: "lisa-emelia-svensson"}, doc_count: 500, flight_count: 0, last_seen: "2026-12-09"}

	lundeg_purevsuren: {name: "Lundeg Purevsuren", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00336451", epstein_exposed: "lundeg-purevsuren"}, doc_count: 35, flight_count: 0, last_seen: "2026-12-09"}

	marcel_amon_tanoh: {name: "Marcel Amon Tanoh", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01838954", epstein_exposed: "marcel-amon-tanoh"}, doc_count: 14, flight_count: 0, last_seen: "2026-12-09"}

	marco_rubio: {name: "Marco Rubio", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01368203", epstein_exposed: "marco-rubio"}, leads: {rhowardstone_v6: "marco-rubio"}, doc_count: 236, flight_count: 0, last_seen: "2026-12-09"}

	marjorie_taylor_greene: {name: "Marjorie Taylor Greene", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00011037", "doc:house_oversight": "HOC-bondi-2026-05-29", epstein_exposed: "marjorie-taylor-greene"}, doc_count: 1, flight_count: 0, last_seen: "2026-12-09"}

	mark_foley: {name: "Mark Foley", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00020509", epstein_exposed: "mark-foley"}, doc_count: 2, flight_count: 0, last_seen: "2026-12-09"}

	mark_meadows: {name: "Mark Meadows", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "mark-meadows"}, doc_count: 97, flight_count: 0, last_seen: "2026-12-09"}

	martha_stewart: {name: "Martha Stewart", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00032303", epstein_exposed: "martha-stewart"}, leads: {rhowardstone_v6: "martha-stewart"}, doc_count: 411, flight_count: 0, last_seen: "2026-12-09"}

	martin_weinberg: {name: "Martin Weinberg", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00009658", "doc:house_oversight": "HOC-indyke-2026-03-19", epstein_exposed: "martin-weinberg"}, leads: {rhowardstone_v6: "martin-weinberg"}, doc_count: 3765, flight_count: 0, promoted_as: "martin_weinberg", last_seen: "2026-12-09"}

	mary_erdoes: {name: "Mary Erdoes", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-staley-2026-07-24", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "mary-erdoes"}, leads: {rhowardstone_v6: "mary-erdoes"}, doc_count: 575, flight_count: 0, promoted_as: "mary_erdoes", last_seen: "2026-12-09"}

	matt_groening: {name: "Matt Groening", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00105921", epstein_exposed: "matt-groening"}, leads: {rhowardstone_v6: "matt-groening"}, doc_count: 27, flight_count: 0, last_seen: "2026-12-09"}

	megane_lemiel: {name: "Megane Lemiel", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01821994", epstein_exposed: "megane-lemiel"}, doc_count: 47, flight_count: 0, last_seen: "2026-12-09"}

	meghan_markle: {name: "Meghan Markle", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA00018556", epstein_exposed: "meghan-markle"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	merwin_de_la_cruz: {name: "Merwin de la Cruz", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00000019", duggan_usa: "EFTA02212889", epstein_exposed: "merwin-de-la-cruz"}, leads: {rhowardstone_v6: "merwin-de-la-cruz"}, doc_count: 14481, flight_count: 0, promoted_as: "merwin_de_la_cruz", last_seen: "2026-12-09"}

	michael_bloomberg: {name: "Michael Bloomberg", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032341", epstein_exposed: "michael-bloomberg"}, leads: {rhowardstone_v6: "michael-bloomberg"}, doc_count: 264, flight_count: 0, last_seen: "2026-12-09"}

	michael_douglas: {name: "Michael Douglas", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00293637", epstein_exposed: "michael-douglas"}, doc_count: 183, flight_count: 0, last_seen: "2026-12-09"}

	michael_wolff: {name: "Michael Wolff", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "michael-wolff"}, leads: {rhowardstone_v6: "michael-wolff"}, doc_count: 6292, flight_count: 0, promoted_as: "michael_wolff", last_seen: "2026-12-09"}

	mick_jagger: {name: "Mick Jagger", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00159143", "doc:house_oversight": "HOC-groff-2026-06-09", epstein_exposed: "mick-jagger"}, leads: {rhowardstone_v6: "mick-jagger"}, doc_count: 180, flight_count: 0, last_seen: "2026-12-09"}

	mike_huckabee: {name: "Mike Huckabee", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "mike-huckabee"}, doc_count: 65, flight_count: 0, last_seen: "2026-12-09"}

	mike_pence: {name: "Mike Pence", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032410", epstein_exposed: "mike-pence"}, leads: {rhowardstone_v6: "mike-pence"}, doc_count: 100, flight_count: 0, last_seen: "2026-12-09"}

	mike_pompeo: {name: "Mike Pompeo", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00010956", epstein_exposed: "mike-pompeo"}, doc_count: 216, flight_count: 0, last_seen: "2026-12-09"}

	minnie_driver: {name: "Minnie Driver", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01726367", epstein_exposed: "minnie-driver"}, leads: {rhowardstone_v6: "minnie-driver"}, doc_count: 3, flight_count: 0, last_seen: "2026-12-09"}

	mira_nair: {name: "Mira Nair", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00300909", epstein_exposed: "mira-nair"}, leads: {rhowardstone_v6: "mira-nair"}, doc_count: 13, flight_count: 0, last_seen: "2026-12-09"}

	mitt_romney: {name: "Mitt Romney", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "mitt-romney"}, doc_count: 430, flight_count: 0, last_seen: "2026-12-09"}

	mohamed_waheed_hassan: {name: "Mohamed Waheed Hassan", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00284965", epstein_exposed: "mohamed-waheed-hassan"}, doc_count: 324, flight_count: 0, last_seen: "2026-12-09"}

	mohammed_bin_rashid_al_maktoum: {name: "Mohammed bin Rashid Al Maktoum", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA01776176", epstein_exposed: "mohammed-bin-rashid"}, doc_count: 81, flight_count: 0, last_seen: "2026-12-09"}

	mohammed_bin_salman: {name: "Mohammed bin Salman", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA00021202", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "prince-salman"}, leads: {rhowardstone_v6: "prince-salman"}, doc_count: 99, flight_count: 0, last_seen: "2026-12-09"}

	mona_juul: {name: "Mona Juul", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00020923", epstein_exposed: "mona-juul"}, leads: {rhowardstone_v6: "mona-juul"}, doc_count: 60, flight_count: 0, last_seen: "2026-12-09"}

	nacho_figueras: {name: "Nacho Figueras", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01814489", epstein_exposed: "nacho-figueras"}, leads: {rhowardstone_v6: "nacho-figueras"}, doc_count: 1, flight_count: 0, last_seen: "2026-12-09"}

	nancy_mace: {name: "Nancy Mace", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "nancy-mace"}, doc_count: 7, flight_count: 0, last_seen: "2026-12-09"}

	nancy_pelosi: {name: "Nancy Pelosi", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "nancy-pelosi"}, doc_count: 166, flight_count: 0, last_seen: "2026-12-09"}

	noam_chomsky: {name: "Noam Chomsky", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00147464", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "noam-chomsky"}, leads: {rhowardstone_v6: "noam-chomsky"}, doc_count: 4359, flight_count: 0, promoted_as: "noam_chomsky", last_seen: "2026-12-09"}

	olga_kurylenko: {name: "Olga Kurylenko", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "olga-kurylenko"}, leads: {rhowardstone_v6: "olga-kurylenko"}, doc_count: 2, flight_count: 0, last_seen: "2026-12-09"}

	olivier_colom: {name: "Olivier Colom", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00284793", "doc:house_oversight": "HOC-hillary-clinton-2026-02-26", epstein_exposed: "olivier-colom"}, doc_count: 1157, flight_count: 0, last_seen: "2026-12-09"}

	pat_benatar: {name: "Pat Benatar", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02052664", epstein_exposed: "pat-benatar"}, leads: {rhowardstone_v6: "pat-benatar"}, doc_count: 7, flight_count: 0, last_seen: "2026-12-09"}

	patrick_demarchelier: {name: "Patrick Demarchelier", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00526372", epstein_exposed: "patrick-demarchelier"}, doc_count: 26, flight_count: 0, last_seen: "2026-12-09"}

	paul_barrett: {name: "Paul Barrett", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00029805", "doc:house_oversight": "HOC-staley-2026-07-24", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "paul-s-barrett"}, leads: {rhowardstone_v6: "paul-barrett"}, doc_count: 2778, flight_count: 0, promoted_as: "paul_barrett", last_seen: "2026-12-09"}

	paul_morris: {name: "Paul Morris", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-band-2026-06-30", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "paul-morris"}, leads: {rhowardstone_v6: "paul-morris"}, doc_count: 30205, flight_count: 0, promoted_as: "paul_morris", last_seen: "2026-12-09"}

	paul_ryan: {name: "Paul Ryan", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032562", epstein_exposed: "paul-ryan"}, doc_count: 185, flight_count: 0, last_seen: "2026-12-09"}

	peter_dundas: {name: "Peter Dundas", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02391253", epstein_exposed: "peter-dundas"}, doc_count: 7, flight_count: 0, last_seen: "2026-12-09"}

	peter_gabriel: {name: "Peter Gabriel", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01764323", epstein_exposed: "peter-gabriel"}, leads: {rhowardstone_v6: "peter-gabriel"}, doc_count: 60, flight_count: 0, last_seen: "2026-12-09"}

	phil_collins: {name: "Phil Collins", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01373943", epstein_exposed: "phil-collins"}, leads: {rhowardstone_v6: "phil-collins"}, doc_count: 50, flight_count: 0, last_seen: "2026-12-09"}

	philip_levine: {name: "Philip Levine", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00066159", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "philip-levine"}, doc_count: 741, flight_count: 0, last_seen: "2026-12-09"}

	pramila_jayapal: {name: "Pramila Jayapal", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "pramila-jayapal"}, doc_count: 10, flight_count: 0, last_seen: "2026-12-09"}

	prince_albert_of_monaco: {name: "Prince Albert of Monaco", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA00297961", epstein_exposed: "prince-albert-of-monaco"}, leads: {rhowardstone_v6: "prince-albert-of-monaco"}, doc_count: 14, flight_count: 0, last_seen: "2026-12-09"}

	prince_bandar_bin_sultan: {name: "Prince Bandar bin Sultan", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {epstein_exposed: "prince-bandar"}, leads: {rhowardstone_v6: "prince-bandar"}, doc_count: 38, flight_count: 0, last_seen: "2026-12-09"}

	prince_karim_aga_khan_iv: {name: "Prince Karim Aga Khan IV", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA02349598", epstein_exposed: "aga-khan-iv"}, leads: {rhowardstone_v6: "aga-khan-iv"}, doc_count: 6, flight_count: 0, last_seen: "2026-12-09"}

	prince_laurent_of_belgium: {name: "Prince Laurent of Belgium", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01764308", epstein_exposed: "prince-laurent-of-belgium"}, doc_count: 9, flight_count: 0, last_seen: "2026-12-09"}

	prince_michael_of_kent: {name: "Prince Michael of Kent", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {epstein_exposed: "prince-michael-of-kent"}, leads: {rhowardstone_v6: "prince-michael-of-kent"}, doc_count: 2, flight_count: 0, last_seen: "2026-12-09"}

	prince_pavlos_of_greece: {name: "Prince Pavlos of Greece", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA02640132", epstein_exposed: "prince-andrew-of-greece"}, leads: {rhowardstone_v6: "prince-andrew-of-greece"}, doc_count: 8, flight_count: 0, last_seen: "2026-12-09"}

	princess_of_wales_diana: {name: "Princess of Wales Diana", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA00011172", epstein_exposed: "diana-princess-of-wales"}, doc_count: 96, flight_count: 0, last_seen: "2026-12-09"}

	princess_sofia_of_sweden: {name: "Princess Sofia of Sweden", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:royalty", extractions: {"doc:doj_ocr": "EFTA01923241", epstein_exposed: "princess-sofia-of-sweden"}, leads: {rhowardstone_v6: "princess-sofia-sweden"}, doc_count: 3, flight_count: 0, last_seen: "2026-12-09"}

	pusha_t: {name: "Pusha T", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA02318709", epstein_exposed: "pusha-t"}, leads: {rhowardstone_v6: "pusha-t"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	raafat_al_sabbagh: {name: "Raafat Al-Sabbagh", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00324373", epstein_exposed: "raafat-alsabbagh"}, doc_count: 232, flight_count: 0, last_seen: "2026-12-09"}

	rahm_emanuel: {name: "Rahm Emanuel", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01788356", epstein_exposed: "rahm-emanuel"}, doc_count: 54, flight_count: 0, last_seen: "2026-12-09"}

	ralph_fiennes: {name: "Ralph Fiennes", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00314488", epstein_exposed: "ralph-fiennes"}, leads: {rhowardstone_v6: "ralph-fiennes"}, doc_count: 33, flight_count: 0, last_seen: "2026-12-09"}

	richard_barnett: {name: "Richard Barnett", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00016865", "doc:house_oversight": "HOC-groff-2026-06-09", epstein_exposed: "richard-barnett"}, doc_count: 6294, flight_count: 0, promoted_as: "richard_barnett", last_seen: "2026-12-09"}

	richard_j_durbin: {name: "Richard J. Durbin", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00016784", epstein_exposed: "richard-j-durbin"}, leads: {rhowardstone_v6: "richard-j-durbin"}, doc_count: 26, flight_count: 0, last_seen: "2026-12-09"}

	ro_khanna: {name: "Ro Khanna", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00163621", "doc:house_oversight": "HOC-bill-clinton-2026-02-27", epstein_exposed: "ro-khanna"}, doc_count: 17, flight_count: 0, last_seen: "2026-12-09"}

	robert_de_niro: {name: "Robert De Niro", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00352899", epstein_exposed: "robert-de-niro"}, leads: {rhowardstone_v6: "robert-de-niro"}, doc_count: 130, flight_count: 0, last_seen: "2026-12-09"}

	robert_f_kennedy_jr: {name: "Robert F. Kennedy Jr.", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00015646", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "robert-f-kennedy-jr"}, leads: {rhowardstone_v6: "robert-f-kennedy-jr"}, doc_count: 44, flight_count: 2, last_seen: "2026-12-09"}

	robert_gascoyne_cecil: {name: "Robert Gascoyne-Cecil", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "viscount-cranborne"}, leads: {rhowardstone_v6: "viscount-cranborne"}, doc_count: 0, flight_count: 0, last_seen: "2026-12-09"}

	robert_lighthizer: {name: "Robert Lighthizer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "robert-lighthizer"}, doc_count: 14, flight_count: 0, last_seen: "2026-12-09"}

	robert_menendez: {name: "Robert Menendez", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032956", epstein_exposed: "robert-menendez"}, leads: {rhowardstone_v6: "robert-menendez"}, doc_count: 91, flight_count: 0, last_seen: "2026-12-09"}

	roberta_flack: {name: "Roberta Flack", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "roberta-flack"}, leads: {rhowardstone_v6: "roberta-flack"}, doc_count: 4, flight_count: 0, last_seen: "2026-12-09"}

	robin_leach: {name: "Robin Leach", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00173093", epstein_exposed: "robin-leach"}, leads: {rhowardstone_v6: "robin-leach"}, doc_count: 35, flight_count: 0, last_seen: "2026-12-09"}

	rodney_slater: {name: "Rodney Slater", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00095919", "doc:irs_990": "IRS990-311580204-202412", epstein_exposed: "rodney-slater"}, doc_count: 30, flight_count: 11, last_seen: "2026-12-09"}

	ron_desantis: {name: "Ron DeSantis", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00011475", "doc:house_oversight": "HOC-majority-report-2026-11-10", epstein_exposed: "ron-desantis"}, leads: {rhowardstone_v6: "ron-desantis"}, doc_count: 68, flight_count: 0, last_seen: "2026-12-09"}

	ron_paul: {name: "Ron Paul", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01298161", epstein_exposed: "ron-paul"}, doc_count: 111, flight_count: 0, last_seen: "2026-12-09"}

	rudy_giuliani: {name: "Rudy Giuliani", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00014243", epstein_exposed: "rudy-giuliani"}, doc_count: 248, flight_count: 0, last_seen: "2026-12-09"}

	samantha_power: {name: "Samantha Power", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01961819", epstein_exposed: "samantha-power"}, doc_count: 63, flight_count: 0, last_seen: "2026-12-09"}

	sandy_berger: {name: "Sandy Berger", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00006374", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "sandy-berger"}, leads: {rhowardstone_v6: "sandy-berger"}, doc_count: 55, flight_count: 1, last_seen: "2026-12-09"}

	sarah_huckabee_sanders: {name: "Sarah Huckabee Sanders", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "sarah-huckabee-sanders"}, doc_count: 26, flight_count: 0, last_seen: "2026-12-09"}

	sarah_kazemy: {name: "Sarah Kazemy", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01778728", epstein_exposed: "sarah-kazemy"}, doc_count: 51, flight_count: 0, last_seen: "2026-12-09"}

	scott_kupor: {name: "Scott Kupor", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01968506", epstein_exposed: "scott-kupor"}, doc_count: 5, flight_count: 0, last_seen: "2026-12-09"}

	sebastian_kurz: {name: "Sebastian Kurz", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA02683646", epstein_exposed: "sebastian-kurz"}, doc_count: 17, flight_count: 0, last_seen: "2026-12-09"}

	sergio_gor: {name: "Sergio Gor", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00173837", epstein_exposed: "sergio-gor"}, doc_count: 2, flight_count: 0, last_seen: "2026-12-09"}

	"sha256:0025005b6af714882c7307189ef8abcf9119b479d9633e8b419e36afbe3be217": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:0025005b6af714882c7307189ef8abcf9119b479d9633e8b419e36afbe3be217", last_seen: "2026-12-10"}

	"sha256:004589febeccd9aa643139c9315ad4ca3f455cf77550ea0726fe5b0ae5dff5f1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:61e810c0f01f22c2596550e5d411f8f58ca01cf36ef8aca6a13f217728e40d88", epstein_exposed: "sha256:df37222fe1a0e2429e85f38314fe836fa23ef2554ca83de95489a8d18f0f2711"}, key_hash: "sha256:004589febeccd9aa643139c9315ad4ca3f455cf77550ea0726fe5b0ae5dff5f1", last_seen: "2026-12-09"}

	"sha256:00519b838ec8bf3687016034d154db3a9546a713ec5a8e516e20a51d670b4508": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ebdb1161eb691228370e717285b1e7f079f96fb29fee589636b8c8c058ec4114", epstein_exposed: "sha256:194aa3bae2d1d1fe4d0b2ca06d918a4a653300291b758aa16237298c93dc355f"}, key_hash: "sha256:00519b838ec8bf3687016034d154db3a9546a713ec5a8e516e20a51d670b4508", last_seen: "2026-12-09"}

	"sha256:005f19070c243811e2966fd205fb93f15057764481bed00735d2e52a717e4c23": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3cc3fbb1c2e13ee33317c3c32dd2ad5fdcfde13fae386251cf6fbb6f8739c3fe", epstein_exposed: "sha256:d80d51bcbedc7bf66857220c6934c60f439a165cb3d515eefb8d50dceb144635"}, key_hash: "sha256:005f19070c243811e2966fd205fb93f15057764481bed00735d2e52a717e4c23", last_seen: "2026-12-09"}

	"sha256:006f6ab77ec8bb12e868b088ce3e7db381875ff86b8c1449e20a0c270e89e124": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:de4d30f14acfebfa9957e5803c315444ae834f1e60c3d23b3c5779612987819f"}, key_hash: "sha256:006f6ab77ec8bb12e868b088ce3e7db381875ff86b8c1449e20a0c270e89e124", last_seen: "2026-12-09"}

	"sha256:0072c74e016ddc3c1753ae1ce63e7250a98038c3929feb6e47a67256a039a4d5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:b4879a0b034b597f3d38cc4e421a799b6dac34f721b1c3789d838ce888c5290c"}, key_hash: "sha256:0072c74e016ddc3c1753ae1ce63e7250a98038c3929feb6e47a67256a039a4d5", last_seen: "2026-12-09"}

	"sha256:0082b9500d651cce6422afe7417fdbb60c4e440880aa5cacd9c1231c2c4ab58b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5353cebc4295d6d9b89e9a8dd29b15059f7927a1fff1c9727b401554edb3e60c", epstein_exposed: "sha256:05ae29a5c51893f46170bf45964429ddd7f1adfd2dcdc294f3912128c4e16c4b"}, key_hash: "sha256:0082b9500d651cce6422afe7417fdbb60c4e440880aa5cacd9c1231c2c4ab58b", last_seen: "2026-12-09"}

	"sha256:00c2ca57a04a787063d8e0f14e3bc27a17e9e3cd0dad8d8483f4ca5e3311a675": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5f63e379e3690e3aebfd7d998bcb4d244e211148c2519cc95cf138eddd273f4f"}, key_hash: "sha256:00c2ca57a04a787063d8e0f14e3bc27a17e9e3cd0dad8d8483f4ca5e3311a675", last_seen: "2026-12-09"}

	"sha256:01063d8620b4c9da01ecafe4c74362f2e8c4ebcf27f588f4c4e37cc8fde0d126": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c3feafc409ec85bef045c98cd937c8dc69a6b282bf8764bad2de4b7e152243eb"}, key_hash: "sha256:01063d8620b4c9da01ecafe4c74362f2e8c4ebcf27f588f4c4e37cc8fde0d126", last_seen: "2026-12-09"}

	"sha256:012e1d82e663596c71d98147cec9515373b4d941fe66c53c7dcf1a61e8fe1265": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:012e1d82e663596c71d98147cec9515373b4d941fe66c53c7dcf1a61e8fe1265", last_seen: "2026-12-09"}

	"sha256:01451d1832dc0b833936c590ad0e7b91d30d5904133f4cb9be9c74282135a62a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:927ff165b1a0aa0724adfde6f11e4f560b0f2305492683765a62648a78f8188b", epstein_exposed: "sha256:47e29e33cbd10ca57bf155e196bda665889c3cc9b568e396564120c89d6bf3b1"}, key_hash: "sha256:01451d1832dc0b833936c590ad0e7b91d30d5904133f4cb9be9c74282135a62a", last_seen: "2026-12-09"}

	"sha256:017184b4f4041b47c41500f2542ec67e5901689510f9beb8c87d0101b608dcb4": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:29a6454cba36c90f38f8d2d37e3ba0819920f70c40edace0e1d4e424b33b4564"}, key_hash: "sha256:017184b4f4041b47c41500f2542ec67e5901689510f9beb8c87d0101b608dcb4", last_seen: "2026-12-09"}

	"sha256:0192770c2fea3f0e0e9acbe6a85e6d96757a2c70d7a42d5ba8bcee1b350224a2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:01ea4c48bc14c31479f3ae5a2a8608a756cb9eaedfa96448e7f4f96dd2dccfc1"}, key_hash: "sha256:0192770c2fea3f0e0e9acbe6a85e6d96757a2c70d7a42d5ba8bcee1b350224a2", last_seen: "2026-12-09"}

	"sha256:01b131a1c4665c8d88777eff98837994872a14be40389d8b545797f3c17c59e2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4", epstein_exposed: "sha256:8c4c3f813019cfbbaff891ee8880a8c6093968875c976a4e5c62729205d05521"}, key_hash: "sha256:01b131a1c4665c8d88777eff98837994872a14be40389d8b545797f3c17c59e2", last_seen: "2026-12-09"}

	"sha256:01e7302fd85b31bacfa5cff975e7dad6d4877930ccd48b2f8495d59bc3d3ddab": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:01e7302fd85b31bacfa5cff975e7dad6d4877930ccd48b2f8495d59bc3d3ddab", last_seen: "2026-12-10"}

	"sha256:0210e4f1eee29fe52c62604be5142d3079419cc04c4a8134b11b1543a01e74b7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09fe1aaf712f3e0a62513b7db745b32f1d353a979f0604165b6f2eb0a718562a", epstein_exposed: "sha256:0da817a2b7e75af131f5a596dcd07f38a3f8241183bede08ffa18a392559ea8f"}, key_hash: "sha256:0210e4f1eee29fe52c62604be5142d3079419cc04c4a8134b11b1543a01e74b7", last_seen: "2026-12-09"}

	"sha256:024d9735967a42cead8c3ab0d5bf0b1ac73ca2a51bdac121e0989d7db489802c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34ec1686234df600fa1d4af687307f7b8ea1a590a7d1b0356c2a7fc8c7f6b3fe", epstein_exposed: "sha256:c25ad40d6d4d7b9d8c26f509bc0520bf81009fec8f5adf2d89de8ccf163d02ad"}, key_hash: "sha256:024d9735967a42cead8c3ab0d5bf0b1ac73ca2a51bdac121e0989d7db489802c", last_seen: "2026-12-09"}

	"sha256:0255f08ae29581995c37a81287fd2c150e89fc68ab7884d7303364f0464e4824": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9c4d5a831a1fd49a434dd22f0747c5399dc21118fef3088d767588af1c04ecf2", epstein_exposed: "sha256:4a4084713489f4d24233a5fa13b690c014b9eec35e7bdaec86ed17c932b80448"}, key_hash: "sha256:0255f08ae29581995c37a81287fd2c150e89fc68ab7884d7303364f0464e4824", last_seen: "2026-12-09"}

	"sha256:025b7d70a3af9cfe1fcc1a97d7e947deac3357e61615ae5bf55fffaf537c0416": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:12450f611f74daa7aeb40a8070f99a05db19c55dcba8a7f12bc74fd6a52b2ec6", epstein_exposed: "sha256:664c1cff6705576bb2838057faf2293551ca1acc91582ace2afb5a9c5a450dc3"}, key_hash: "sha256:025b7d70a3af9cfe1fcc1a97d7e947deac3357e61615ae5bf55fffaf537c0416", last_seen: "2026-12-09"}

	"sha256:028b1bf33a19957b7a329a6ad6998005a21a8291d22f99e75a636643f52b91d1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d5014c8ce8df27d135c2928a10c64c04bd2c638d64baa1796f6feb53f571b423", epstein_exposed: "sha256:b40e6b3d3e298ac6e626b04196d1bac5466a78bf22dc9ee64559f4e269ca4a26"}, key_hash: "sha256:028b1bf33a19957b7a329a6ad6998005a21a8291d22f99e75a636643f52b91d1", last_seen: "2026-12-09"}

	"sha256:02a29d8f7c986eeb9c2eebc3d25d02b43af3a9cd94a2f65b3af02b204c51d68f": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:02a29d8f7c986eeb9c2eebc3d25d02b43af3a9cd94a2f65b3af02b204c51d68f", last_seen: "2026-12-09"}

	"sha256:02acb122c22fd491f5d4464b7615b687e50806ab8eae225084713f5f540bfd73": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:343d1801f7ca67a758412e815558d914762592a1c0c2180ff1ec33e1ca60836e"}, key_hash: "sha256:02acb122c22fd491f5d4464b7615b687e50806ab8eae225084713f5f540bfd73", last_seen: "2026-12-09"}

	"sha256:02b4b91d1c0dd91a3f00bdbdfa7a5087e75ed99b699831a95b35e8379cabd116": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f36b1cb26362cd54a068999839d322ce7e28bb589fc76b23f825e8d154ed078d", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:073a9b61962b30b69dd09ab8722d7e9ebef51033c0bfecda82ce6bc9090c208c"}, key_hash: "sha256:02b4b91d1c0dd91a3f00bdbdfa7a5087e75ed99b699831a95b35e8379cabd116", last_seen: "2026-12-09"}

	"sha256:02f9cb3ed96063cb2b784fdf1934756abd156f7034d1e910ae49636588d9fd7c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6ff26fb9f477600d91f506fbd4d87925ac2878315777cbf9609c3301fbdb6ed0"}, key_hash: "sha256:02f9cb3ed96063cb2b784fdf1934756abd156f7034d1e910ae49636588d9fd7c", last_seen: "2026-12-09"}

	"sha256:02fbff0a8a0d90c4036d0a5b2a2afd0c36f42209671538203caf8f15ac1fff39": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:486761eb9b56d55cfb178ed309b19475a1fd5c6c04d91bd86c223102640fd3d2", epstein_exposed: "sha256:e9048cb5b80a6ea7c978d59815ae953e131178be2e359b29784eabae2cd32a61"}, key_hash: "sha256:02fbff0a8a0d90c4036d0a5b2a2afd0c36f42209671538203caf8f15ac1fff39", last_seen: "2026-12-09"}

	"sha256:03972f4f117b8ee3205eb3f7935768904933f2d0e0239ff87af3970ff6c8a155": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b5b99bfe1ffa6491533bad3081b58c55282bb3fd9c13d0f5104da5e30848e26b", epstein_exposed: "sha256:be5a247161dcf70b34fb65f1dc9ad6fe528809006b22609ea237ba40f6357a73"}, key_hash: "sha256:03972f4f117b8ee3205eb3f7935768904933f2d0e0239ff87af3970ff6c8a155", last_seen: "2026-12-09"}

	"sha256:03c6ef99e4c1fe965c1a6f318fbd556f6d5588f7642f8ccbed70e8e3e275aae8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:47c2548517f4a66d9d34174831d9db06d98ceaf8227d03b56183fa53eeebb6bd"}, key_hash: "sha256:03c6ef99e4c1fe965c1a6f318fbd556f6d5588f7642f8ccbed70e8e3e275aae8", last_seen: "2026-12-09"}

	"sha256:03c91a90aed40ab760f35e85a30b6409d46d1ebe38a41b6ec51553c7fa8879f1": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c24fcd61981626e4278107ee7bc0c36217df2d43b252cb617b8b96413e72bab2"}, key_hash: "sha256:03c91a90aed40ab760f35e85a30b6409d46d1ebe38a41b6ec51553c7fa8879f1", last_seen: "2026-12-09"}

	"sha256:03d75b6359f3cb1527644c4e55922117b40b172e21774773d2952721165938eb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c71abf5f11747111a8dfb07a13388c0f59bada6b157aa804564cb644f2307854", epstein_exposed: "sha256:fdb52d1e3eb9f47ec47ff67333c6c3a9b1138cf10e2ce755c9d55b24d708661f"}, key_hash: "sha256:03d75b6359f3cb1527644c4e55922117b40b172e21774773d2952721165938eb", last_seen: "2026-12-09"}

	"sha256:03e7fd60090a234e386b874378628c0049a78c4030bd9724ce510d083e89de5b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:95c9c1424cc79f0c0ae298fa24f89948ca54fdbc1cb62b7fcbbc5907b79c8cdc", epstein_exposed: "sha256:bff5583ce4efd766357f4d65fcb4d190460592932ccef42aba35f0ce87dd1437"}, key_hash: "sha256:03e7fd60090a234e386b874378628c0049a78c4030bd9724ce510d083e89de5b", last_seen: "2026-12-09"}

	"sha256:0403a6d0832021ffe14dffd4027cdc5745604776fa33ed61b9c78c33f8d5e8d8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fb4c3a52708239640c9e8783a09f958315e5fd84f59c8f61169c05f02b9949d6", epstein_exposed: "sha256:1acf85b7b44a797b055a29bf985f62f05e7345e3d7f7fc5c024d3ce732f8a1cf"}, key_hash: "sha256:0403a6d0832021ffe14dffd4027cdc5745604776fa33ed61b9c78c33f8d5e8d8", last_seen: "2026-12-09"}

	"sha256:045429fdfd37339dd760f3f5e20eb761f2ec9f9f4f7288f357683d0014c8b738": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2b84a46bf1847d5597973f6b645f74efb3d7f80bb4215542f00d201bdcd87358", epstein_exposed: "sha256:946cf3f51244ca85f496451d8e9891b4cb3d2655529eaad62dc1cd54e644885e"}, key_hash: "sha256:045429fdfd37339dd760f3f5e20eb761f2ec9f9f4f7288f357683d0014c8b738", last_seen: "2026-12-09"}

	"sha256:047dd777354487c59540c50e9f845211a246f17a8be1a5336b7392a23bcdbcf3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e67e009d10fae4d270626b0d9cbcf2aba0adbd1f173ddf194d91f913595cd464"}, key_hash: "sha256:047dd777354487c59540c50e9f845211a246f17a8be1a5336b7392a23bcdbcf3", last_seen: "2026-12-09"}

	"sha256:0488e264ee168c50bf7fa7d7d4ed4e48187eae87c52647f752722608de3b1133": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:54404ecfe914a7cc218cf65a2e6dd801d01512ce60c130b47eb2db78bc697980"}, key_hash: "sha256:0488e264ee168c50bf7fa7d7d4ed4e48187eae87c52647f752722608de3b1133", last_seen: "2026-12-09"}

	"sha256:0493479d36dd4b9f282bfa2925abd3e6fc2b599e8493890ba02f99df63b9f571": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:0f0a0d049039ed811cf94cfdeb6e80003053681ab0381a8d4d4e712b2379a4cf"}, key_hash: "sha256:0493479d36dd4b9f282bfa2925abd3e6fc2b599e8493890ba02f99df63b9f571", last_seen: "2026-12-09"}

	"sha256:050809e05386d881b4a46b2c2a547a0c86c9084ea25e41a56602945614f982dd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ea88dbb081a11063b7d77413f5c093c730709d8c60d64d16e70c0205c86dceda", epstein_exposed: "sha256:21d16d1303a03ccdcb3cc7f34a4d00f86e3a4948f1eb9f000e57aca7f114f662"}, key_hash: "sha256:050809e05386d881b4a46b2c2a547a0c86c9084ea25e41a56602945614f982dd", last_seen: "2026-12-09"}

	"sha256:0522c8d6472229b260f6388a4f6636ad0000575924499691481643ffe9249463": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c737b93173865143c893633e9aed3cc83c736fa73d0900a41723958a304a659f", "doc:house_oversight": "sha256:73d748da8a0ae3079acd337d65877c765d8f953a40344f1dbae763248bb86641", epstein_exposed: "sha256:66c020367d30cb1a727a6eaa87cb5add5585d15078e2fba21168a94460d743f9"}, key_hash: "sha256:0522c8d6472229b260f6388a4f6636ad0000575924499691481643ffe9249463", last_seen: "2026-12-09"}

	"sha256:05503b2029b79354c0c301416aff4f5d17b8cb2b98f2fcb32373ac60fe94f59d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b94ea0069c7cf2ce5f3834519d584b75103c8265d7420bbaddf21844b0c9dc3e", epstein_exposed: "sha256:a570035befa664302ef4116c907dbb415196ba240fcaa55a83f345a1a780760d"}, key_hash: "sha256:05503b2029b79354c0c301416aff4f5d17b8cb2b98f2fcb32373ac60fe94f59d", last_seen: "2026-12-09"}

	"sha256:05587be36eaeca5ebcf340417be1755a1d2bdb85853eba3548b737c10082556a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:01ea4c48bc14c31479f3ae5a2a8608a756cb9eaedfa96448e7f4f96dd2dccfc1", epstein_exposed: "sha256:828f951eaa25c15c85312dd97bdd2ed6484021ce0b3e34304c6a0c5dc55eef0f"}, key_hash: "sha256:05587be36eaeca5ebcf340417be1755a1d2bdb85853eba3548b737c10082556a", last_seen: "2026-12-09"}

	"sha256:055cf56e918172f10b1dddf4f3bc32f1cee36ba329d47cc938d487531f52e535": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6c04b7ac421d8ae202c6887367653c4801cfe2f9255b20da5da3fcb9eedd7f16", epstein_exposed: "sha256:49bedc7d663ee267c9fa27cf52264a0fb08ae9de736310fc12952c5f6c06b258"}, key_hash: "sha256:055cf56e918172f10b1dddf4f3bc32f1cee36ba329d47cc938d487531f52e535", last_seen: "2026-12-09"}

	"sha256:05a5248c67dbd42476af1c780a6892718cee168d79d76e991635977b83e15cc4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6f7bc7839ea5b0ebbeaf64b67b7d5c6a8c8435e6fe17e8feffd15dead8bd9cdc", epstein_exposed: "sha256:d958df44cbd211657abe1c98332a638eccca3349e34c43967027b91b681abcec"}, key_hash: "sha256:05a5248c67dbd42476af1c780a6892718cee168d79d76e991635977b83e15cc4", last_seen: "2026-12-09"}

	"sha256:05b794ecf61590383a9a7a038428d6a63630458de432b90e46c750f43e599900": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6b95153ff3550239ea1b395e707df6a5b468512be6734a79e6e91e387ac2b51d", epstein_exposed: "sha256:ea74712fa26da3bd5defbb69bd403370145a2d75c836125c95963e0a9eb1ba5e"}, key_hash: "sha256:05b794ecf61590383a9a7a038428d6a63630458de432b90e46c750f43e599900", last_seen: "2026-12-09"}

	"sha256:06036d9a8c8b5cee5e1daa382125b0dff74b546862f1e251a0f3da4f7b02cbff": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9205249bc316977aab3a43f25571a84ea02c2d18597275f8b74ccf24ec707f0f", epstein_exposed: "sha256:4067d633f8cc64eae34ecead6e019f227dbd078509c121d1d5a46babaa43ded4"}, key_hash: "sha256:06036d9a8c8b5cee5e1daa382125b0dff74b546862f1e251a0f3da4f7b02cbff", last_seen: "2026-12-09"}

	"sha256:060a7925b0e4a0ed7485492d08c40fa4b64abe7a853fa26f69f24a1950378cf3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:312680ebeef2cd5ae353713a805d98e6dfd02c63a63ae80427ddd1f056c7fbdb", epstein_exposed: "sha256:d58f5e65db9b862cf5d83f10dd9245706994fa8b90d3571cc39a624511fe08e3"}, key_hash: "sha256:060a7925b0e4a0ed7485492d08c40fa4b64abe7a853fa26f69f24a1950378cf3", last_seen: "2026-12-09"}

	"sha256:0611d3b0d5d4fc4d5d6ffd8a11a70e490258755bb982dce925dfa9377e62151f": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0611d3b0d5d4fc4d5d6ffd8a11a70e490258755bb982dce925dfa9377e62151f", last_seen: "2026-12-09"}

	"sha256:0636d974f103d351ba284de3aa6799b8b5a247097fc8801b93a0ef62e299925f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a3b80b6cfcd66aceb7b6eb14f279d00f5330a51398c89e1ea311a3d50829fb79", "doc:house_oversight": "sha256:2e93823faa8bc28b1901f65d05c3fdfe8308b1bc4d20e4d719488077b93ef861", epstein_exposed: "sha256:05a8693eaef66b2376c12f1aa32eb06006cf5b4ff399c50106080e416ea3e00d"}, key_hash: "sha256:0636d974f103d351ba284de3aa6799b8b5a247097fc8801b93a0ef62e299925f", last_seen: "2026-12-09"}

	"sha256:065b45d1ed05d6500a1ce37be3a879fc3664fd371222c8308973b756c0000854": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:0e555e5c6f6f641342b2a7a10b97fce16d92f879346e3d8970c12713e8e0f09f"}, key_hash: "sha256:065b45d1ed05d6500a1ce37be3a879fc3664fd371222c8308973b756c0000854", last_seen: "2026-12-09"}

	"sha256:06707f6a4c822231c4e0ab43c7b244ec9b03ca05dd09104eb68260394a8576fd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75f22c09242249bba62227ef715ebc28c2ebf021ecbe8665046d31f4365eb659", epstein_exposed: "sha256:906723bc3c2ccc2ad3dcfbc191a6e9fc54750f7cfe849a5d0b9e93ab20dd978a"}, key_hash: "sha256:06707f6a4c822231c4e0ab43c7b244ec9b03ca05dd09104eb68260394a8576fd", last_seen: "2026-12-09"}

	"sha256:067aa50db4ff4b7e398c62e761a2c99bbf42441847fcd9f3810d4b89f1d6e303": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:17a3af21d34bd1732ed70bd9f25135e8b094f07ac510f293b60ebd3fd1401dd2"}, key_hash: "sha256:067aa50db4ff4b7e398c62e761a2c99bbf42441847fcd9f3810d4b89f1d6e303", last_seen: "2026-12-09"}

	"sha256:0725dae96bdfbd3dd4cd2dde55b053870034e82406b28752a2092fb79a8997e4": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0725dae96bdfbd3dd4cd2dde55b053870034e82406b28752a2092fb79a8997e4", last_seen: "2026-12-09"}

	"sha256:072b7f95313475bc471aa273c6b81f665669c76c904a8ff91a4a1d6dcc0ad3af": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f17b3014c4de181338462268ad3c2595f76491d40279ce5bab6edf2113b32316", epstein_exposed: "sha256:89f0834150cd6e47fcd3ef4a96bc1b5ff143dc4c68e0cd99a35a274d5aca773f"}, key_hash: "sha256:072b7f95313475bc471aa273c6b81f665669c76c904a8ff91a4a1d6dcc0ad3af", last_seen: "2026-12-09"}

	"sha256:0739fb2c2f7191a7455ef8c15495c5b23e32b6b97cf50dc5402219a15cf58eb6": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0739fb2c2f7191a7455ef8c15495c5b23e32b6b97cf50dc5402219a15cf58eb6", last_seen: "2026-12-09"}

	"sha256:07890c902685886c454807121370868d56a43e86f2ff0a8f4a5f967cc04b6e37": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:1ba89648f1ef28ec0f4b294597a4cab66d2a719a106049b6bf6f0b42197bae83"}, key_hash: "sha256:07890c902685886c454807121370868d56a43e86f2ff0a8f4a5f967cc04b6e37", last_seen: "2026-12-09"}

	"sha256:07a77adeecbd0f3bb9a74f8840b14c4f50963220dca93a7972c8f47a4e3de7d6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3a719657532511dcd27d99dbb36dd974e6c4c3d6cf1ac3a701a38ac91fdb73df", epstein_exposed: "sha256:9d4938e6f1f52f433980591b885a944b907ed73b12e8a17f56283c8825154bc9"}, key_hash: "sha256:07a77adeecbd0f3bb9a74f8840b14c4f50963220dca93a7972c8f47a4e3de7d6", last_seen: "2026-12-09"}

	"sha256:07b13068a975a8e7f3b439c696b4602914267964c1d018bd3613a9a3a0d04c50": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:07b13068a975a8e7f3b439c696b4602914267964c1d018bd3613a9a3a0d04c50", last_seen: "2026-12-09"}

	"sha256:07c262f804297c42eafaf24841f398a40d1d58927159d431587d88407a1251b5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5b3f0c1e4955677b00883cc02300cb4937374d0b6514ab39e57ca26e26cb116f", epstein_exposed: "sha256:e0be27ec32de26f2bce84718c2f3225d176954350c5356a59f9d1dad53e01a6b"}, key_hash: "sha256:07c262f804297c42eafaf24841f398a40d1d58927159d431587d88407a1251b5", last_seen: "2026-12-09"}

	"sha256:07c495c26dc9ecfa3a39716ec3d14fa602b82121a08ee47c605904b669940932": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:78b895ac298790787cfe81e8f71762cd58b029aa5c00c28dad8e9eef638799e7", "doc:senate_finance": "sha256:01b72014687c71e8ed4391e9c7e2e599a9ce4cda8c40d2e0b4cd72292c8a7d10", epstein_exposed: "sha256:6764098eaf722a8d3353e991a0685e145530caa749cbc21eb6b6f9adc1f004ee"}, key_hash: "sha256:07c495c26dc9ecfa3a39716ec3d14fa602b82121a08ee47c605904b669940932", last_seen: "2026-12-09"}

	"sha256:07c64e47efdb5d87d3e4cef0c701f99ad1468d25d73c1b220de79e086af0d9bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2e2bd4c1dfdcbfab6d0307ab6476a1f06bca9ff5bf0025f6f63b5bfc535b3bba", epstein_exposed: "sha256:19f5df1efc87f869b46345f7919be09c8c33ae78d48ac426ddb149be591aacd9"}, key_hash: "sha256:07c64e47efdb5d87d3e4cef0c701f99ad1468d25d73c1b220de79e086af0d9bf", last_seen: "2026-12-09"}

	"sha256:07d6e16315d2f0879627e2d409104881f155a0f4d36cfeb5dc188c09311ddedf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7cfb3889f5011581940c4aad4cee73e2edc74bb973c46f86d7ded98825fe5dcc", epstein_exposed: "sha256:00a9eefe8935733ed054e0d64d8d4f4e1f099797ddc87c7d0028fd5b436ddf1a"}, key_hash: "sha256:07d6e16315d2f0879627e2d409104881f155a0f4d36cfeb5dc188c09311ddedf", last_seen: "2026-12-09"}

	"sha256:07fe914ac56a695bbc48a274f5390f2a6ea91b9652c9e012b3f69d14c98f0dd4": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:bf35bb23c57263b25cbf162aec5311bc2cdc4678d2f21f03a2ed939a23420627"}, key_hash: "sha256:07fe914ac56a695bbc48a274f5390f2a6ea91b9652c9e012b3f69d14c98f0dd4", last_seen: "2026-12-09"}

	"sha256:081444fcdf4415a4cc5668f5cabac9f9d3833e84ffd00c7505b02272e77b6f82": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4e804e653fc2e47d0258689f99389423a823ed3a3004324f286e87a7d2e4828a"}, key_hash: "sha256:081444fcdf4415a4cc5668f5cabac9f9d3833e84ffd00c7505b02272e77b6f82", last_seen: "2026-12-09"}

	"sha256:08473a003322c2f3db1577d43dc34483230a8f27e10adc116a47831646248cac": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:08473a003322c2f3db1577d43dc34483230a8f27e10adc116a47831646248cac", last_seen: "2026-12-09"}

	"sha256:086433e4bf096eb8025763abba98066265409695999c0c3284f4fa0a078c6306": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2f7572d6dd86318593978be575568a02605431bd79b42befc5f1aea13e392bed", epstein_exposed: "sha256:ef5a0cfe7a778376e905a67742c89ee0a20470e95df359531d1d08e63b7ebbc9"}, key_hash: "sha256:086433e4bf096eb8025763abba98066265409695999c0c3284f4fa0a078c6306", last_seen: "2026-12-09"}

	"sha256:088d3084cb4dc0050417a2d2b9a4d50fee61ffe05e6cef05b538825727adb97a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:83df4f90d109eaa9645edc68cb52713c1b57ef105d94b90a8cca9737f90356c2", epstein_exposed: "sha256:53433f0b63ad7cc5ad3654459c4477156f5b119a4152cb302221b795d7e11dca"}, key_hash: "sha256:088d3084cb4dc0050417a2d2b9a4d50fee61ffe05e6cef05b538825727adb97a", last_seen: "2026-12-09"}

	"sha256:08948998b83dc16f91da0d8c8d1c069e699fda44ebd64a525c009384e39a72f1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0aeb18fb89ba2d7dede724175b45fb9c2b26b914fc9b06039149810121151edc", epstein_exposed: "sha256:f50f1e459cfef18fde619bbf9e46b35cb0b6508f2d7b2be10b993774a79fd782"}, key_hash: "sha256:08948998b83dc16f91da0d8c8d1c069e699fda44ebd64a525c009384e39a72f1", last_seen: "2026-12-09"}

	"sha256:08aa0dd887f1b9f3b6f22b6781d0d0bbe6b21d04e2b7be9242bd47f6cb596de2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e5326a120736bcb240e4b0ebc8d6ef73b497752700ea263fe5525d7b1118720d", epstein_exposed: "sha256:e789f17c3dc19e1da1ef00345018ad680379de5375cf3e52940ba226e0032589"}, key_hash: "sha256:08aa0dd887f1b9f3b6f22b6781d0d0bbe6b21d04e2b7be9242bd47f6cb596de2", last_seen: "2026-12-09"}

	"sha256:08c898c0e16cd0ebd99df5041adfb2fdc1a26e68e24f577616afc6dc7563aa20": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e8d6b9a5c27443e34435f335bcfbd975d9c592e93732aed268bd375786835352"}, key_hash: "sha256:08c898c0e16cd0ebd99df5041adfb2fdc1a26e68e24f577616afc6dc7563aa20", last_seen: "2026-12-09"}

	"sha256:08d1fc2d7daa9024e789155201f12678296f20ff40fd8b7206183fe8d113d67d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d991499efabb55c4201e5cd964af658b34fd4455261ab6395912a334d080340e", epstein_exposed: "sha256:dcb0bf9e9796f02395cfcc41fc798b53cda5102197f7a3f16e4dd0789905c444"}, key_hash: "sha256:08d1fc2d7daa9024e789155201f12678296f20ff40fd8b7206183fe8d113d67d", last_seen: "2026-12-09"}

	"sha256:08d3911ae07e566d350aba82614dc593fed91a1cf88822067358bb9a07c80d46": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:02b5569f251b991575d93487775fd491cb04fb219bea36c28b5f90394ac40343"}, key_hash: "sha256:08d3911ae07e566d350aba82614dc593fed91a1cf88822067358bb9a07c80d46", last_seen: "2026-12-09"}

	"sha256:08f1fe56188b750e3f0dcedbbb7086281f73447ec8cd1df05aa74bfbff6b9f8b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:33f85a60fc2471e5f5906c68fdd1ec032da52d018c99409660f217d844e70599", epstein_exposed: "sha256:6c61c54f9f09ad648e218c85dc8d0b37a5412e33ce91bd0c9b6c584b2231141a"}, key_hash: "sha256:08f1fe56188b750e3f0dcedbbb7086281f73447ec8cd1df05aa74bfbff6b9f8b", last_seen: "2026-12-09"}

	"sha256:090eedce4a733bbcf57cbfbea50593f250dc4923acb4da471d53259313857ebc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:538709f1b1270358dfa7cdcc3c3afcb2db4d8bf8aa46ce316a70a8158bf4a004"}, key_hash: "sha256:090eedce4a733bbcf57cbfbea50593f250dc4923acb4da471d53259313857ebc", last_seen: "2026-12-09"}

	"sha256:0932d6c3f6cd7fb0c387ff9185da2652c352d0c435ef19e75679f4bc8fdb99e8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:39f8b3229a324efd0f324394511dba172df9cf2c1521c1770cbd90b871af860e", epstein_exposed: "sha256:5a778001ac95776b5d577a8b4ffb9e8ca26046685ab9a92acbeb6521e0ecb356"}, key_hash: "sha256:0932d6c3f6cd7fb0c387ff9185da2652c352d0c435ef19e75679f4bc8fdb99e8", last_seen: "2026-12-09"}

	"sha256:0954cc49b01349f1e33739d2264fc6082c68888fd54bdb2c5ceefe0f08e98308": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0954cc49b01349f1e33739d2264fc6082c68888fd54bdb2c5ceefe0f08e98308", last_seen: "2026-12-09"}

	"sha256:09746582bf68e070f713810367fb57c5aa65f8f5b5e0cae77e0be4ee02b15ab4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a5c73b14fae62cb7402cf163ca0acd6ac5617743f99e51b64565536b9199a7b3", epstein_exposed: "sha256:21a40871d89c4728191a05129b8740c28d1bcbfeeb9779981510e1e69b626739"}, key_hash: "sha256:09746582bf68e070f713810367fb57c5aa65f8f5b5e0cae77e0be4ee02b15ab4", last_seen: "2026-12-09"}

	"sha256:0a083f11c5439b9757f247af326feb1cd07a9b91531744dea53f38064ba6d315": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9162e954022cdc29302c0d722488bedc4d84f72cd5a98ce48f830bae1a1aa393", epstein_exposed: "sha256:4603d73ce4c56a5278c3c36f0a1da9159a2842d79544772355b3bf5d4ddb7c53"}, key_hash: "sha256:0a083f11c5439b9757f247af326feb1cd07a9b91531744dea53f38064ba6d315", last_seen: "2026-12-09"}

	"sha256:0a0926f086cf86b94d75e935739910c9b68a65882094d04311037476208ac545": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f520e32840f4d1ed263aafcda8a6ab61fd3a8f09b06c2bba9f267ac5cd51588f", epstein_exposed: "sha256:dae66a8115bc72614f81c6589e14d67c56cfc6a30adc7c3239e6bc8b4effd2ff"}, key_hash: "sha256:0a0926f086cf86b94d75e935739910c9b68a65882094d04311037476208ac545", last_seen: "2026-12-09"}

	"sha256:0a15775dd1563d1350701a645f9690de23b13b24699250b5499ef02914cb7d0b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6fcd51ed61a1ced2c3c481faaf5acd351ec4772706b97d5d46b3c1dcf0fb2351", epstein_exposed: "sha256:e39292945d14741dc55064a61dd260b1d7630171b1fc613ecf95eae432287867"}, key_hash: "sha256:0a15775dd1563d1350701a645f9690de23b13b24699250b5499ef02914cb7d0b", last_seen: "2026-12-09"}

	"sha256:0a2e448c2d2dfe2d0afb5c2b7aa537e29d94c294a1ecef0e7176b2d610623ab6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:67d5ad345b5bf6cc71854602f935d3198b366d48739eb6815451035729310335", epstein_exposed: "sha256:0eaa3110f048a4fcb574336764284da13d086198099ee673122af1c7fdd78071"}, key_hash: "sha256:0a2e448c2d2dfe2d0afb5c2b7aa537e29d94c294a1ecef0e7176b2d610623ab6", last_seen: "2026-12-09"}

	"sha256:0a54d1964e6bf240c9b13aad449c3985d1f3c0c62d2684f8892a1ab0f22be6f9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:95c9c1424cc79f0c0ae298fa24f89948ca54fdbc1cb62b7fcbbc5907b79c8cdc", epstein_exposed: "sha256:43f46c95543029fd27ff8c7107d8423c177a2a395ff5cb947f1f96317e57ec60"}, key_hash: "sha256:0a54d1964e6bf240c9b13aad449c3985d1f3c0c62d2684f8892a1ab0f22be6f9", last_seen: "2026-12-09"}

	"sha256:0a99bcf1c6871178c771ae6ef75b5792dba3b029b534d255496b973c8a3aba43": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2f678a8287fb18534375360dbe8bfd5e0e8dfd74b9f10ad53b7b1b6c2af73477", epstein_exposed: "sha256:eb7ee695d4f7dd23e1135c2e09c18ff8c4f7dfa7799c95e72fdfaf4e0dcc9114"}, key_hash: "sha256:0a99bcf1c6871178c771ae6ef75b5792dba3b029b534d255496b973c8a3aba43", last_seen: "2026-12-09"}

	"sha256:0abec443a0ae980b454e920dcef24fe7f1a429373cbe64feb61c7d6cc0ed35ce": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:01ea4c48bc14c31479f3ae5a2a8608a756cb9eaedfa96448e7f4f96dd2dccfc1", epstein_exposed: "sha256:5779a52f7a2546d768c34da1da0ec2f949431ad3c98b7b83162b5c66403cfcc1"}, key_hash: "sha256:0abec443a0ae980b454e920dcef24fe7f1a429373cbe64feb61c7d6cc0ed35ce", last_seen: "2026-12-09"}

	"sha256:0b3f0ebfe544d26c48d33204e5814ff0c8faf2c31c503d844b40948127876fd7": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0b3f0ebfe544d26c48d33204e5814ff0c8faf2c31c503d844b40948127876fd7", last_seen: "2026-12-09"}

	"sha256:0b49c9b46235791afa9b3f33608ac5deec76a5f1b5643d63ba1bfbba50d6dafd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3c440865fa2a36cc67d02fad37025971a26ce0f6d121b5b384638bf94b98eb9b", epstein_exposed: "sha256:b5a27af1cd528f146241a74fbb4ce3243777d9ecdd7026b3cbe04aa5a7e2711c"}, key_hash: "sha256:0b49c9b46235791afa9b3f33608ac5deec76a5f1b5643d63ba1bfbba50d6dafd", last_seen: "2026-12-09"}

	"sha256:0b4b436d9a7281f128c7dc1fbf5dc397da29f45547888db4004c5d069b867df2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5353cebc4295d6d9b89e9a8dd29b15059f7927a1fff1c9727b401554edb3e60c", epstein_exposed: "sha256:d72416d6740505eac77918a092b710e8c20b0f1d0dc2e51367da3bc76db5d6e6"}, key_hash: "sha256:0b4b436d9a7281f128c7dc1fbf5dc397da29f45547888db4004c5d069b867df2", last_seen: "2026-12-09"}

	"sha256:0b4f58e471639e1083a1eca517c3632df069de677d239acc4bac61ce628ec728": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8167677f24a59aad71866694a9bfdb343e5ff073714590e772930d1b6cec4720", epstein_exposed: "sha256:de81b722e3d9f49ad5dcf6c9459361348e55aef529befa6bfaf7906110cad8d7"}, key_hash: "sha256:0b4f58e471639e1083a1eca517c3632df069de677d239acc4bac61ce628ec728", last_seen: "2026-12-09"}

	"sha256:0b837ca66e7a5e0dff4d71c27553b9fae1b3be6ae1b5483ee53994a1e0746953": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:911e8d2c952bbe032dfa7750d0a232fb6425d297c999d24f93e4beaa601c65aa", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:9b0fd4714e1dab3d9b460af1c4d6495b68314f55d4edc99084a068b48d2e9595"}, key_hash: "sha256:0b837ca66e7a5e0dff4d71c27553b9fae1b3be6ae1b5483ee53994a1e0746953", last_seen: "2026-12-09"}

	"sha256:0ba52e5124b3d1c51abf642ce85ff81230f2cde28059d3a6ebe5636e5b8335b6": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3cf0e22deb37561d135469ef32dca450d42a04543aa57f71721a3cda3df0edc2"}, key_hash: "sha256:0ba52e5124b3d1c51abf642ce85ff81230f2cde28059d3a6ebe5636e5b8335b6", last_seen: "2026-12-09"}

	"sha256:0bb9f29744730d8a156a370899a0b05b42304966a4fc6f4a97d12be60dc9cce4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3a1f3b5cf6bac2b12004ed73d2271eefa2fa54a3eb5a086b1f05b713dc232989"}, key_hash: "sha256:0bb9f29744730d8a156a370899a0b05b42304966a4fc6f4a97d12be60dc9cce4", last_seen: "2026-12-09"}

	"sha256:0bbf095887a40a2e61243bf305bd901b6122df35347d446b41f0a4e472ccf432": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bfa7c878135e5b45bbd77a0b47465ad4fc5e289844190179318990ec17edc576", epstein_exposed: "sha256:55e9ebd66d1f172a487734eefd2f7f1f2e7ece56f22107c05542661c21a74cdc"}, key_hash: "sha256:0bbf095887a40a2e61243bf305bd901b6122df35347d446b41f0a4e472ccf432", last_seen: "2026-12-09"}

	"sha256:0bd13dc59768d0c839c337d31390eaccaffee408813ebaffdb5e29579d89cfb5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:20d94d79aa4423459ea893cda0ac439d982a9fbfebf0153f6bb2cb9f6892b632", epstein_exposed: "sha256:2080b96a5e10021eedc189d07d92d8cbdc2b6ac2b532fc3b57ca7a71e8982ce6"}, key_hash: "sha256:0bd13dc59768d0c839c337d31390eaccaffee408813ebaffdb5e29579d89cfb5", last_seen: "2026-12-09"}

	"sha256:0bea9d7dd223a7acc0c4b1f380d8246d73b9b80926d4e2ad19a6a97655926f49": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7c1aab03bc0cc924e35b88486f80b57f5d756f4851f2c5f4a4980bebd9f1b489", epstein_exposed: "sha256:6825a744987680de8fdb84f0699b2051cea119adcb31258e725a3c49c73e3595"}, key_hash: "sha256:0bea9d7dd223a7acc0c4b1f380d8246d73b9b80926d4e2ad19a6a97655926f49", last_seen: "2026-12-09"}

	"sha256:0c0ba082ba5a85c0117925596a501b43d7404e587b6555b03d56abdd9ee0b545": {status: "rejected", reason: "spelling variant of glenn_dubin", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0c0ba082ba5a85c0117925596a501b43d7404e587b6555b03d56abdd9ee0b545", possible_duplicate_of: "sha256:84c486b33ec346e0d0deea45170e09cbe9ca6f4198ac6df23cb31e862587151a", last_seen: "2026-12-09"}

	"sha256:0c0f4b84563b752f5f79e3cbfb71304a6d945ef8490489708d54989d58c3222b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34ec1686234df600fa1d4af687307f7b8ea1a590a7d1b0356c2a7fc8c7f6b3fe", epstein_exposed: "sha256:601cef786c096d5ccd60e36b8b0f9d53b165bee05321389bb2b4c51e1908f961"}, key_hash: "sha256:0c0f4b84563b752f5f79e3cbfb71304a6d945ef8490489708d54989d58c3222b", last_seen: "2026-12-09"}

	"sha256:0c1fe4862d79123ea8976fdfa983e78f63abd8d6181c031a3871b41cc5e319b9": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0c1fe4862d79123ea8976fdfa983e78f63abd8d6181c031a3871b41cc5e319b9", last_seen: "2026-12-09"}

	"sha256:0c29eca0fa57d0a2674542715c689162c3a3eccfe29360fd0d2e9631aa579bff": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a21f7b591b9d367c3a2e00a794946fcbdb8110e055d80af903319accbe22b7f7", epstein_exposed: "sha256:10f0ca25f7e725c38476aab5657a6bf4a4a5eafdba3216144da1f4728ccb06ce"}, key_hash: "sha256:0c29eca0fa57d0a2674542715c689162c3a3eccfe29360fd0d2e9631aa579bff", last_seen: "2026-12-09"}

	"sha256:0c3d2e677e35f2c848eb0679d08da13c99c777acaad3f4cf0bc426e11d65f7f0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:684982c91231dee0154b47deddef3f0876a36e07e2a9eb3bd962724949e2715c", epstein_exposed: "sha256:feb0b9c800ceffc6219dea4e39367857d53a649eb4cc1af960b807ddee78c47d"}, key_hash: "sha256:0c3d2e677e35f2c848eb0679d08da13c99c777acaad3f4cf0bc426e11d65f7f0", last_seen: "2026-12-09"}

	"sha256:0c66ae7c633a0944f257a83062f15245eeb80fc6b7e512ef5afc12cb38abec32": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:89450e2f8bd87d7319f490490e1178604032ffee45efe28e0c9a53c4772a3ead"}, key_hash: "sha256:0c66ae7c633a0944f257a83062f15245eeb80fc6b7e512ef5afc12cb38abec32", last_seen: "2026-12-09"}

	"sha256:0c8c6c943e76803442b32f3c49c35d929a676f4d3692418423e33da8e90eac8b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8d8f9b4198b54b5e8ce43b62fada53f5ac05f5905cab5847b9d1acc0e3e7db0b", epstein_exposed: "sha256:1ccadd3462d2ace4f6271c5f675d7d24f5f951f5b130dbd12a2a2f6bbc05a5aa"}, key_hash: "sha256:0c8c6c943e76803442b32f3c49c35d929a676f4d3692418423e33da8e90eac8b", last_seen: "2026-12-09"}

	"sha256:0cbcf90943a19f099e26cd6e16889c711ba99b4c5350b50e940170f5da2489f2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2b3cedc0a600e4f24cbd1ab87d772eabfdc9d7f813ea71841b50489a4ed26425"}, key_hash: "sha256:0cbcf90943a19f099e26cd6e16889c711ba99b4c5350b50e940170f5da2489f2", last_seen: "2026-12-09"}

	"sha256:0cd0df176113609408cd2d105386e84121cbde75bf29331470256719f67fe141": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2df0b4ba752b97e9198226d41ab6355c02131a4e2a27ae8a01840b631590fa1a"}, key_hash: "sha256:0cd0df176113609408cd2d105386e84121cbde75bf29331470256719f67fe141", last_seen: "2026-12-09"}

	"sha256:0cd6312adbfd7454420f8603a9857482df5ab56d02d50c5c03ade7b0e1041962": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:41f0e2dceffdde05c52e7de1d4d96b7d8c2b08b64790b8bf0867a43d2eca3bef", epstein_exposed: "sha256:43814c6bdf317b2ec7bda9108b300d15bef19252a70329f3f7731a235a57db9f"}, key_hash: "sha256:0cd6312adbfd7454420f8603a9857482df5ab56d02d50c5c03ade7b0e1041962", last_seen: "2026-12-09"}

	"sha256:0cfa8a8900752e424ff63a509e067e0b2119675f1d8503bc4af17dd4439ce9ad": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e46965b7077881fe57addb7567aae08bda6263f897dfcc18c802c3079b4186b3", epstein_exposed: "sha256:8975709a6ea83fd49936b1a97104632e185c656151229ca0c689bde996a1dabf"}, key_hash: "sha256:0cfa8a8900752e424ff63a509e067e0b2119675f1d8503bc4af17dd4439ce9ad", last_seen: "2026-12-09"}

	"sha256:0d6a7d8dd6141be878f79a5a6cd14e37a09f09e9dfa516850c3a40df72b7073e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8c3bfd9a5ed8dda5dfeaf2c7efe7d60a220b1ed1dce98a0037fcc741f0d1caf6", epstein_exposed: "sha256:9530f4890c6e92e55e69c3fc8c6a81997ea87710e09d18037d8b0aa37383f929"}, key_hash: "sha256:0d6a7d8dd6141be878f79a5a6cd14e37a09f09e9dfa516850c3a40df72b7073e", last_seen: "2026-12-09"}

	"sha256:0dee24a59798060af20692dad61cd4ccbc628345741ab9ae1e7ebe9964ba5eae": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6d502f09231a7366c821447f78ec928c18b111585c550468d5aeeef9ac289a3a", "doc:house_oversight": "sha256:14dbf162be46c8644538c5daa455c0268fc0651b96ada0dcf262477571d9b00f", epstein_exposed: "sha256:4b39b3eb7b072c070026d459306c1dcb9b6fda1baeb87e8150d140b79c633cdf"}, key_hash: "sha256:0dee24a59798060af20692dad61cd4ccbc628345741ab9ae1e7ebe9964ba5eae", last_seen: "2026-12-09"}

	"sha256:0e2275bd45d10e5a264ccabd86574908785d9992cfb6303645be1544bdf13c0d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e39dbbbbfcf201fb77a0e093d4caeb8c7b90759f5a8faee5958dce02a9ccac23", epstein_exposed: "sha256:981bbf59b506b42ca59bffb7543ab04544ac66bc17e641d37747924170640adc"}, key_hash: "sha256:0e2275bd45d10e5a264ccabd86574908785d9992cfb6303645be1544bdf13c0d", last_seen: "2026-12-09"}

	"sha256:0e3647fccee8d24e085aa1e40c9478244ba4db23f3381fe7eb01485f80a3a721": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e19455811a549e56ac6c48100bfbb0b8c04667c271a0e9a90854299d26962041", epstein_exposed: "sha256:310b30c0b7b2a00ed4184bc1ba4eddb9e2ed297c2fb6ab2a9f99070069f89932"}, key_hash: "sha256:0e3647fccee8d24e085aa1e40c9478244ba4db23f3381fe7eb01485f80a3a721", last_seen: "2026-12-09"}

	"sha256:0e374a6e4172e2485cb12dd9f1539d583c00ddcde4733a7e08b5792b9abe5ce1": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0e374a6e4172e2485cb12dd9f1539d583c00ddcde4733a7e08b5792b9abe5ce1", last_seen: "2026-12-09"}

	"sha256:0e562539680f71366868c9d1467eb525a6fa87551b59a149ea1848c8c1aad44e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:55218d9975e9238756efa35f282b60deec9500ddbb169139d03e0ddf4f78549b", epstein_exposed: "sha256:b6e5c2e5065d0c38f8925cdcfc5f742cbf1f10ea8670decd8637acfafe855198"}, key_hash: "sha256:0e562539680f71366868c9d1467eb525a6fa87551b59a149ea1848c8c1aad44e", last_seen: "2026-12-09"}

	"sha256:0e70ce99679e0f98e5ca61039adc0164d9844758b6528902f7072f2b8326f0ba": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e326b6666ac97289872730f7d9c1717b9d8ca54fec34c2507d5c33acecb2adf7", epstein_exposed: "sha256:469310db78e98fc9f7bfce4662d187fb7a4c217f8f8242d5056d33cc5a6f2fa1"}, key_hash: "sha256:0e70ce99679e0f98e5ca61039adc0164d9844758b6528902f7072f2b8326f0ba", last_seen: "2026-12-09"}

	"sha256:0e93ef63f92c80ea6313a9e2ebb30adb2eced634f249d045c1fa7c25384d4fee": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:0e93ef63f92c80ea6313a9e2ebb30adb2eced634f249d045c1fa7c25384d4fee", last_seen: "2026-12-09"}

	"sha256:0ed9bd9373ff72bade468a5ab6afac057c2de3b1ab91f350cdc4feab1827aebe": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f4f1eb9f3887db80d1aee5332880c339fc23a89a38d231406ffe71187f6e5aa9"}, key_hash: "sha256:0ed9bd9373ff72bade468a5ab6afac057c2de3b1ab91f350cdc4feab1827aebe", last_seen: "2026-12-09"}

	"sha256:0ef11cdfa9afd6a656719811d21cac9719e57210945df550cb58f1732f74cddf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ca41731b0ee0c4b1f1a3a97ae174b3f96db0f9aa8f3a1f76d2462245f2068435", epstein_exposed: "sha256:80a23db96aed1856f15b478095e35dfcc25e923c20699971ab537e9438732ec5"}, key_hash: "sha256:0ef11cdfa9afd6a656719811d21cac9719e57210945df550cb58f1732f74cddf", last_seen: "2026-12-09"}

	"sha256:0f37514cae2dbb211904b87e87af6ad54dea99ba070d7c25bb6422e286772ef1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7ae427737da8b608c23806eb400782786a1ca2da81b0ea25d150f57bcca6113a", epstein_exposed: "sha256:b915e0b0c7b2df50ba7f8fe59a16c729500c91e280598f15e35b558b5acbb757"}, key_hash: "sha256:0f37514cae2dbb211904b87e87af6ad54dea99ba070d7c25bb6422e286772ef1", last_seen: "2026-12-09"}

	"sha256:0f4f37e01922088717d9156511d52923c916be515272dbe73e9eb495be323528": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9ab8dcb410898901cdb142dd9ec141481f86512e68fa2e22b7fd19f4e4bffa2d", epstein_exposed: "sha256:90a48906a6a1710d20a4e2a5a74c2c7ac46d5d0f8661d3a7f45a44d4f0a1450c"}, key_hash: "sha256:0f4f37e01922088717d9156511d52923c916be515272dbe73e9eb495be323528", last_seen: "2026-12-09"}

	"sha256:0febb7efc48598f0834b520f4a4392b85eaf33d27061ee50f650b257e667db8d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4", epstein_exposed: "sha256:6bac4c755b99bd9e60593e9890bfbd02569076466f63a192fd6caf7fd62902bd"}, key_hash: "sha256:0febb7efc48598f0834b520f4a4392b85eaf33d27061ee50f650b257e667db8d", last_seen: "2026-12-09"}

	"sha256:0ffe14ab1073b15139ce0c08d83d8377ef18b055451de54805e697ff2d54a1ff": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:69d037cc620dd8a7caf670b9879625705fdcc8518cecfb55775b52bf6889c0ee"}, key_hash: "sha256:0ffe14ab1073b15139ce0c08d83d8377ef18b055451de54805e697ff2d54a1ff", last_seen: "2026-12-09"}

	"sha256:101da54fd0fd596cde4c08161c1de52018a67030ca5f81e1ccc21fe75630cd73": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c361defe558f36d09f16c87a3713423ad05d171b4d28119f19251188c3b533b5", epstein_exposed: "sha256:7a4923cf5f0476610c9d91ff78b288bfae3bb3482a45f1e7db8a2e65dc06d286"}, key_hash: "sha256:101da54fd0fd596cde4c08161c1de52018a67030ca5f81e1ccc21fe75630cd73", last_seen: "2026-12-09"}

	"sha256:104a5533b1bd0565bed027e3398855395625c73873a14390775622958529e250": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b2f8312cad74535edd1ace37006cf2f4232161889c6ee99e08851c2a522ad476", epstein_exposed: "sha256:c3c951ef954432ebe879935194e97e6568b298376cd541c50c6177dd187404bd"}, key_hash: "sha256:104a5533b1bd0565bed027e3398855395625c73873a14390775622958529e250", last_seen: "2026-12-09"}

	"sha256:104b24535fac0ba108f1ad066a8ff294a0c640da9e3d34cf43147fff5e3beb36": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ce82e88b94d1577954f8006c41b4e8f5a1e38eaf4cbc83a872fac46b43e9af9d", epstein_exposed: "sha256:bce4f695e2d486a50a10b272242bbe2512b0905cb47ed06c95cd2444455967c0"}, key_hash: "sha256:104b24535fac0ba108f1ad066a8ff294a0c640da9e3d34cf43147fff5e3beb36", last_seen: "2026-12-09"}

	"sha256:104c59f2f33daa26049a593fd26cabed9a3fde1f9a0ca1ff0d1016b1d25f67f3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2144ed7fbdda0fa7fc82219a449788ee1eb22d9d6781e3c7922dc40f507638af"}, key_hash: "sha256:104c59f2f33daa26049a593fd26cabed9a3fde1f9a0ca1ff0d1016b1d25f67f3", last_seen: "2026-12-09"}

	"sha256:105213fd99deeb4bb971eecfbf154dc661a5955d7a161a3aa4e0234d43fda180": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ddeb6ff64710ddd6f550a9a9718785d33ef0a90b8a5fd6a2d0d3da8550ee998e", epstein_exposed: "sha256:9c7e9f0c3afee7a801d937622c916643ec8ec821caadc490e3fbc4cd05732852"}, key_hash: "sha256:105213fd99deeb4bb971eecfbf154dc661a5955d7a161a3aa4e0234d43fda180", last_seen: "2026-12-09"}

	"sha256:10714017b2f8f39ad23cbf92154d6d1c9c4eacd91a780c463e9f34990a2b0b76": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:efeb31c58eb4dd72c7bf7d0025fea33640563ca6c5e5d3f8888b15d1b3ef86a9", epstein_exposed: "sha256:be821bd1aa2e6208c5440566a52bd73e44fdbdba79374eabf701ab970d430a4c"}, key_hash: "sha256:10714017b2f8f39ad23cbf92154d6d1c9c4eacd91a780c463e9f34990a2b0b76", last_seen: "2026-12-09"}

	"sha256:108386c0da2463b09f4d905dd73439e41e59bc88c44fdf059d0d8193cb99ab9d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:19ca2e4dde3a6756cd2c3a2da324e6b0581d89b3443de080648e4b61de79592a", epstein_exposed: "sha256:2cb15183b931e537b47e3bb0a153d53f2ddab6a77020dda084684d168ab44cff"}, key_hash: "sha256:108386c0da2463b09f4d905dd73439e41e59bc88c44fdf059d0d8193cb99ab9d", last_seen: "2026-12-09"}

	"sha256:10cbc0b0393c24c101522b05296c6f16deef5d67770f5ed08939cc410d1d9bd6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6ef74ecc634d0857d0d33687b9318604c9fb55eff282077cddfc63157d89e55f", epstein_exposed: "sha256:232b5016c86a6d3f76c014e10f954a38f1fa26dd7182d1aac88e096c2ed13feb"}, key_hash: "sha256:10cbc0b0393c24c101522b05296c6f16deef5d67770f5ed08939cc410d1d9bd6", last_seen: "2026-12-09"}

	"sha256:10eb1f0b3a2a7bfb627e333a822da280f9dd9e7d6d71e5705eb06fcdda68f9e9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:aee58cb5c6636d8716700d933b6424017ab0fb3e7995cdd9f5b0bf829b5f68ba"}, key_hash: "sha256:10eb1f0b3a2a7bfb627e333a822da280f9dd9e7d6d71e5705eb06fcdda68f9e9", last_seen: "2026-12-09"}

	"sha256:10ecce8b1ad00d8549f0a22b1b82f157c53fb041b958afa8f52119fe9749fc65": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3a0c769ad779bd6433eac48cb262719135cdce41631eb6f9376988182b03142b", epstein_exposed: "sha256:d11ef18b8789e9c7cdce72c3299b8c7274b649cd7d5255b3f216f9b73c965b41"}, key_hash: "sha256:10ecce8b1ad00d8549f0a22b1b82f157c53fb041b958afa8f52119fe9749fc65", last_seen: "2026-12-09"}

	"sha256:110885f5d22b904e0c0c358f0170deb956d2aae67054491c5b9536e084406339": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7e3248d943b4de8d6fd82be0e95e1f16172d1bec5b78473545c443ee3393391a", epstein_exposed: "sha256:34c97baebe2b2b4ced2d803c204a6d0a4f726e4067fb6b61ab2f628159bfb876"}, key_hash: "sha256:110885f5d22b904e0c0c358f0170deb956d2aae67054491c5b9536e084406339", last_seen: "2026-12-09"}

	"sha256:11389730e664fd37029672b8be66622f983c0830594c2e3f7da8582bce5e8a3e": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:11389730e664fd37029672b8be66622f983c0830594c2e3f7da8582bce5e8a3e", last_seen: "2026-12-09"}

	"sha256:114f03a69b0cb45840d6340ad989fdf8b6615ec2d4e8e8b4221274eebe9437d1": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:114f03a69b0cb45840d6340ad989fdf8b6615ec2d4e8e8b4221274eebe9437d1", last_seen: "2026-12-10"}

	"sha256:11985db3cd7cfd11799364728f2946599825175597e4e4a1aef797cab2aaf54c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b55b221b7903b922ba0b249becdf59e795c051d8066fd262e86439124370c7f6"}, key_hash: "sha256:11985db3cd7cfd11799364728f2946599825175597e4e4a1aef797cab2aaf54c", last_seen: "2026-12-09"}

	"sha256:11c5fce960d53e1e36bab956d3ccb2a58240be679847dac8e129bdda992c10e6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2b111a9d374f02c108f276072cbee5309c08ba69bf2e0d26518df94a718edc4b", epstein_exposed: "sha256:f11ca03c7f3f2e5a372434c0ae6243db627b921d4f10e16d57a057e0ab510090"}, key_hash: "sha256:11c5fce960d53e1e36bab956d3ccb2a58240be679847dac8e129bdda992c10e6", last_seen: "2026-12-09"}

	"sha256:1217e6d342694ba821c87666cee7e1823dc5ea37e2ee7d9b335a448ed902c47e": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:1217e6d342694ba821c87666cee7e1823dc5ea37e2ee7d9b335a448ed902c47e", last_seen: "2026-12-09"}

	"sha256:12389c7d61535316e2744423e543afdc8c79d61f4fd78b67520fa16c117b5986": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ed898688cce2b32ac74ca9552b44938afa181e837cd0ae4682327810c1d0d67b", epstein_exposed: "sha256:7a8dcd27d7aa722d70deaca8cb72bb656a27dfabb125c301b221d78538062b79"}, key_hash: "sha256:12389c7d61535316e2744423e543afdc8c79d61f4fd78b67520fa16c117b5986", last_seen: "2026-12-09"}

	"sha256:1253f7f90f349493103a813330e98d1c1c0a6a4aa40d08d2ab2e3399c83f61f7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:70bcb899b6a6029328c302b51fa8bc7da9a374284447a3467a793e1202116c66"}, key_hash: "sha256:1253f7f90f349493103a813330e98d1c1c0a6a4aa40d08d2ab2e3399c83f61f7", last_seen: "2026-12-09"}

	"sha256:1280f50ad61737bc3a249b28611896b7dc68be0e8bb406c32c2d0e99201ed778": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:627aa683e433885c96a8ff2b406edd9132fc42529afaa509d79d46176f8c12db", epstein_exposed: "sha256:a6de11275319dee2e2a6435979d86d69f6d240a1fa307bf30fe1dd82d0582269"}, key_hash: "sha256:1280f50ad61737bc3a249b28611896b7dc68be0e8bb406c32c2d0e99201ed778", last_seen: "2026-12-09"}

	"sha256:1289f47f9fc462a91a67efd669de93026d5d292a5b7bfedb1669cb37603c9f08": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:04d87315f68bf71df7268b27f82e6e981b514951573846f2ae59cdad4367875e", epstein_exposed: "sha256:708d27354c3c0cd6e066e163a53955245862b69639e1733a7c0de38b2db4ea2f"}, key_hash: "sha256:1289f47f9fc462a91a67efd669de93026d5d292a5b7bfedb1669cb37603c9f08", last_seen: "2026-12-09"}

	"sha256:128c0d9a1ee1f523fd068a716834cfc0009892233f95d8bb2ec6bb080adf2f87": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:25466dcd4595b4fa9b680aa64b49517a315969dd7c3199bf26be420cb5ce115d", epstein_exposed: "sha256:bb4c9650f382b5b50a40404533848d84bd4173e0cb71944bac0d2ff1a0719c57"}, key_hash: "sha256:128c0d9a1ee1f523fd068a716834cfc0009892233f95d8bb2ec6bb080adf2f87", last_seen: "2026-12-09"}

	"sha256:128ff5c4124c1addf08f0c241fd6159076baedb75fc3238570947df0b1f15c7b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:791029a0c03e1a4848aa3e2cc46069b352ee8be4d4886af198f4cc3d9d54c9a8", epstein_exposed: "sha256:ac90c22ec947a96cd02a638635ffe9cb807c7559c585e2f5572b618df39f0f8a"}, key_hash: "sha256:128ff5c4124c1addf08f0c241fd6159076baedb75fc3238570947df0b1f15c7b", last_seen: "2026-12-09"}

	"sha256:12a0493472d2c7206c0dc5424144153adff5a1e5fa99053641f43d74c92ea425": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ba6290dc42f56d079a009fc9e2699ec4fba52a1577650d946953bf90167e5c9a"}, key_hash: "sha256:12a0493472d2c7206c0dc5424144153adff5a1e5fa99053641f43d74c92ea425", last_seen: "2026-12-09"}

	"sha256:12fb3e3d0f6876208421b91496b4acc6ed51252519cc47bf68ea0f717115fa6b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f030c7520925dd273af7cf07a52c15746e6981343e3cda222c1d3d57e028ff42"}, key_hash: "sha256:12fb3e3d0f6876208421b91496b4acc6ed51252519cc47bf68ea0f717115fa6b", last_seen: "2026-12-09"}

	"sha256:13592fd2bdc2571041273377e4b858e26abf46e7843a81d015472d600c029300": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f54a0a34350caad82dbb138f51ea2c07551093eac6a5a558978211d7e16ba850", epstein_exposed: "sha256:4ec9968f221a0f615710ea26033eeb7d634e7c62437af9a764460d0784623000"}, key_hash: "sha256:13592fd2bdc2571041273377e4b858e26abf46e7843a81d015472d600c029300", last_seen: "2026-12-09"}

	"sha256:1364c00df482679f446bd37297b70482a430f17be90ca3474ac16da9811fe256": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d28e30afdc4375af371c93f2d9c8730bdfb2517e6ba213c7e482bd6a077cbbf8"}, key_hash: "sha256:1364c00df482679f446bd37297b70482a430f17be90ca3474ac16da9811fe256", last_seen: "2026-12-09"}

	"sha256:1369b3cbcb31bd38494301895270873bf7ccbbcb9bce8794ed87a5d4de2f5a54": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:29ea06aef523db7bd8f8c57d1d191038acc2585e512a32d9c11c8e7c3c4f727a"}, key_hash: "sha256:1369b3cbcb31bd38494301895270873bf7ccbbcb9bce8794ed87a5d4de2f5a54", last_seen: "2026-12-09"}

	"sha256:1401d4d31320884e00c808fd05b04b65d418b8a9def52daa7dc1fa2cd10059d5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8b91ab7c42fff1e46d7be3aef9611f7497083eab14a9f5387e6c56dca0848fd5", epstein_exposed: "sha256:8ef97e2ebba7c328306ae0dc25c2a26236f01716a20b9daf9de93e37bbbcc8aa"}, key_hash: "sha256:1401d4d31320884e00c808fd05b04b65d418b8a9def52daa7dc1fa2cd10059d5", last_seen: "2026-12-09"}

	"sha256:142d6d02d8ddec02f32f97da6cf11f0f4f974874570209c908f647c1b4e88ae7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:40608bb17758ea805a5c6041653dfa2b28200f6cb8c324fd98184c281d50ea56", epstein_exposed: "sha256:95ccbf177410d84175e3743827fe837613511ffec1c183319495b47f18d45018"}, key_hash: "sha256:142d6d02d8ddec02f32f97da6cf11f0f4f974874570209c908f647c1b4e88ae7", last_seen: "2026-12-09"}

	"sha256:14701c570d3c1f3fccf9a677844e6ef38f13cd762122ab5e39c9c794e8f9aa5c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:492ed0fd6f853603802676ea31cb0977e5c209fbde4b19e9c2f1896785c81528"}, key_hash: "sha256:14701c570d3c1f3fccf9a677844e6ef38f13cd762122ab5e39c9c794e8f9aa5c", last_seen: "2026-12-09"}

	"sha256:14be503862b62b7f73a3df181c130e195e24716f2516d735afda4739d271da4e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b5168ae65d7e7fab535da98a770a47c661bda376193e94c31733c1cff13eaa2b", epstein_exposed: "sha256:338d404771e4b8b10f521b95293e3f64c1ffc07e9de712d3f3d8d1f9485bee66"}, key_hash: "sha256:14be503862b62b7f73a3df181c130e195e24716f2516d735afda4739d271da4e", last_seen: "2026-12-09"}

	"sha256:14c36a3741d1158e5830a38fc87ab6008616334973e22f6110352fc6148b48c5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d4d5344303218691959311e64604fde927c36c389ae650eff6f04d2cb0479c8f", epstein_exposed: "sha256:d9bff605349191bdddfb85a9a1864ebf322ea0b748561cd371db0e3088417fba"}, key_hash: "sha256:14c36a3741d1158e5830a38fc87ab6008616334973e22f6110352fc6148b48c5", last_seen: "2026-12-09"}

	"sha256:150f8c834e2807799daf2a60de6535835020acad92331bc886b2a17fdc380809": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dfd2637f144b169dff518247b45d6606abf14da1d3e9bed819e7a919598bf84f", epstein_exposed: "sha256:6b78f5fc1c6cd86e2bf16ca498a57d65d0c20da8e0e96671ee76580dd692827b"}, key_hash: "sha256:150f8c834e2807799daf2a60de6535835020acad92331bc886b2a17fdc380809", last_seen: "2026-12-09"}

	"sha256:152aed25a28e2330bdc9ba2324c4df3724b0341e2dcebaac357324238c52d9cf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:92e3a379ca6c81ee292e3511678a057d598145190a0bf50c4c8b5098269a994f", epstein_exposed: "sha256:43880f03064922232416cce32526d7486455acd7da7bc51dac43d70992ee1355"}, key_hash: "sha256:152aed25a28e2330bdc9ba2324c4df3724b0341e2dcebaac357324238c52d9cf", last_seen: "2026-12-09"}

	"sha256:1576c781fc58cffcffc7df09546ef6ad5acbadb6790dfe174e39f87ee72defb3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:28fb9ae48043bff7bcc32dd646c98a60445ec5fd66481186ee6cd9bbbc18fda4", epstein_exposed: "sha256:abe4e28f1f07dcdfa9a55d46567ccb19dff89f8b7e2eef902010e651dded91e7"}, key_hash: "sha256:1576c781fc58cffcffc7df09546ef6ad5acbadb6790dfe174e39f87ee72defb3", last_seen: "2026-12-09"}

	"sha256:1593ad1cd96e8ae49cbbbf75139fd900f5d00f418885e3eaa345f6b6a8401c5d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ce82e88b94d1577954f8006c41b4e8f5a1e38eaf4cbc83a872fac46b43e9af9d", epstein_exposed: "sha256:e27a9f16e2c5bb90da953796eb56e77bc0ae73fe1c47c7935116c423526c81ff"}, key_hash: "sha256:1593ad1cd96e8ae49cbbbf75139fd900f5d00f418885e3eaa345f6b6a8401c5d", last_seen: "2026-12-09"}

	"sha256:15c722ea44f65c6457fd640b385c9537d7f081e271bcb8fdeeae2caebff070bd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7062024bdead0571d6a2db482b2fe55fbf02bfbc7a22f6832f9f842cd61d27b2", epstein_exposed: "sha256:cdd98297435321220a4d1b6586e983d78b7a189dbf96f288fe78cf3556799b89"}, key_hash: "sha256:15c722ea44f65c6457fd640b385c9537d7f081e271bcb8fdeeae2caebff070bd", last_seen: "2026-12-09"}

	"sha256:15ca7c3e175ac2e1838d24a551189d83ab14ebfa9d96009dd1aeb300982c00c9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4b7ac47b01aa67f43fc77044a1cfad947878d35459e91be6fe90f8e843b3cab1", epstein_exposed: "sha256:29f1ec0c7cb9dff4ae610b5c6dcdaf1184cc552f152ee951f167d8b7a4f80514"}, key_hash: "sha256:15ca7c3e175ac2e1838d24a551189d83ab14ebfa9d96009dd1aeb300982c00c9", last_seen: "2026-12-09"}

	"sha256:15f18bcb1214895d4b4aeb299e68934766d738e22768cd652dd4083dd7cdb08e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f0831bc87e9273cf33a1261bee2f4d57cf1b4435bbe5b5b53e07c2932d147726", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:855dc4a77bf2e6498191bce7cb281b62a1e461f48068e1be9a0b47822e1157b6"}, key_hash: "sha256:15f18bcb1214895d4b4aeb299e68934766d738e22768cd652dd4083dd7cdb08e", last_seen: "2026-12-09"}

	"sha256:163996120e6b2b1e689bcab2cdeea5066c506aeba997b3ca772f738b0ebbe696": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5860b62d10df78990ddd3466a7f5ab7de8a881f1cc6057a8add265c525c398d8"}, key_hash: "sha256:163996120e6b2b1e689bcab2cdeea5066c506aeba997b3ca772f738b0ebbe696", last_seen: "2026-12-09"}

	"sha256:166851dcb0cd38dc4902e581a2ba3f319ebafe0354b10ef4b0b54bd67dc0e72a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:166851dcb0cd38dc4902e581a2ba3f319ebafe0354b10ef4b0b54bd67dc0e72a", last_seen: "2026-12-09"}

	"sha256:16738debd8e283477d775f82703f2d454abc20973117f63c711bc9505d428b7a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:16738debd8e283477d775f82703f2d454abc20973117f63c711bc9505d428b7a", last_seen: "2026-12-09"}

	"sha256:16b7de5feb44d3968bd04dbb3baeb73e9fc9946feec704e1504ed992deb735bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8ec219d8cafe235b7c6a40590fe7351cfdfdf0fde0606ac511567deb47d0638f", epstein_exposed: "sha256:3428625e31afcb7d8b6272ddfa5f37f77eeb6216e83135bf10b2b8c0d819460f"}, key_hash: "sha256:16b7de5feb44d3968bd04dbb3baeb73e9fc9946feec704e1504ed992deb735bf", last_seen: "2026-12-09"}

	"sha256:16e329b94091f50c8eaf4b3ad492ad99483b78546546876ec3bed04e2c8d26f4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8f9e768d21f7ec4329d974223547eed38a20d2b6be1438342a18da5c47f4b834", epstein_exposed: "sha256:9feaacdb1ab95e708fa4ace8779a10a5f550137b380be94b2a5c6f9c302435d4"}, key_hash: "sha256:16e329b94091f50c8eaf4b3ad492ad99483b78546546876ec3bed04e2c8d26f4", last_seen: "2026-12-09"}

	"sha256:16e34168708608189d5a3f29fecb31340383020740327c640feb9be365414f18": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:019c0ba0d230f99a9253c763890bfd052e5bb34b995bfacd8da5a1ec2e89939e", epstein_exposed: "sha256:45a078e2a61fe256f355fcfb7fee809fade7a3cb9c0abcc7df9c6a27f12117d5"}, key_hash: "sha256:16e34168708608189d5a3f29fecb31340383020740327c640feb9be365414f18", last_seen: "2026-12-09"}

	"sha256:178ada33274968dcf712876ec70ee3d518edc3e0fd9617199ea95ebf02d5a834": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e67e009d10fae4d270626b0d9cbcf2aba0adbd1f173ddf194d91f913595cd464", epstein_exposed: "sha256:f8a6c5458e1b5388df2709ca898a561272a76642daf7840dc9703bb836212cf5"}, key_hash: "sha256:178ada33274968dcf712876ec70ee3d518edc3e0fd9617199ea95ebf02d5a834", last_seen: "2026-12-09"}

	"sha256:1793fd8237eaad38118489ac03876ac90f0a331928e3591fd15b4d14dc708adb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:20d94d79aa4423459ea893cda0ac439d982a9fbfebf0153f6bb2cb9f6892b632", epstein_exposed: "sha256:2ce3184f6acfb00600364eb057a11e89b43d43484bdfe1c3f3923dcd01f55b2c"}, key_hash: "sha256:1793fd8237eaad38118489ac03876ac90f0a331928e3591fd15b4d14dc708adb", last_seen: "2026-12-09"}

	"sha256:17989581faa421ee56c31c8ee0457e8418bdee38ed0a587f791892bfed7f852d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0d0360b86151b472414cafdb4e05e59cc886eeff74e0d1b639aa4739002f51ce", epstein_exposed: "sha256:23d6f701b7d6b7074f005cc86d46904772cfcf32fa307d49052710c193d64565"}, key_hash: "sha256:17989581faa421ee56c31c8ee0457e8418bdee38ed0a587f791892bfed7f852d", last_seen: "2026-12-09"}

	"sha256:17a32ed728a9bae18b5f9d307bfd59cde5c237273f0ed418d2dbbb4006e5225e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:61abdfbef451bbddbafcbf4af03c717eb2b195bf222fcd44a27381804a944e10", epstein_exposed: "sha256:935337d9c30fdeafa219ad83194ef80e6f7d696dc807086d68d0e781cce76f73"}, key_hash: "sha256:17a32ed728a9bae18b5f9d307bfd59cde5c237273f0ed418d2dbbb4006e5225e", last_seen: "2026-12-09"}

	"sha256:186514d1ed411be28e744f5a8a6ef33bc8fbb2599b95b516779f14a6fd18b502": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:74e0ad7abb393e779bf1c18108cf8f40ea2d8cfd81f5ee0c2fa96e2904782177"}, key_hash: "sha256:186514d1ed411be28e744f5a8a6ef33bc8fbb2599b95b516779f14a6fd18b502", last_seen: "2026-12-09"}

	"sha256:1893aa75804206e21e8a0aedb090c90e20168471171e5c04f505fff0d330b5e1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8e23a654e7c6b5a13ad928e50c4da251a4d4f4626e6ed0427471a016ab13b819", epstein_exposed: "sha256:46fa0ca200bde9232a360c7a930cb0083469785a1c82cac96a864c911c7ee0fb"}, key_hash: "sha256:1893aa75804206e21e8a0aedb090c90e20168471171e5c04f505fff0d330b5e1", last_seen: "2026-12-09"}

	"sha256:18a50e4b4a1ba859e7e782156113fe188251484b77a1023f896003ec627deb5d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a3a7d15d5d74e1247c0f17cc8b91744344c1d9210f16704f48d37fe80bbc7002", epstein_exposed: "sha256:9041e7aadb899fb2c76e5450a6f7e8d9052f01eb9403549d76b93ca212956111"}, key_hash: "sha256:18a50e4b4a1ba859e7e782156113fe188251484b77a1023f896003ec627deb5d", last_seen: "2026-12-09"}

	"sha256:18e3e425b1e533ee04321dba8039b7caef7bfe74cfe607bcdcd1549af47e1f13": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fd01a894f1cb0148f235f2fa8dd7e854939a973048bab7320d990518c97f0b23", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8"}, key_hash: "sha256:18e3e425b1e533ee04321dba8039b7caef7bfe74cfe607bcdcd1549af47e1f13", last_seen: "2026-12-09"}

	"sha256:18e856acebdb35edf65d49bd1e41d8702ec097c9bfe3b8e1bee1279ffaa25be6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:96d8dfe435495e64a54c6d9842cd80d6e6688da48056bc6d6aef4d01d74eef25", epstein_exposed: "sha256:3a69427b4d3c4009410223ff03597b2fc7c9a9d10e171d0519f95fc59389d4bf"}, key_hash: "sha256:18e856acebdb35edf65d49bd1e41d8702ec097c9bfe3b8e1bee1279ffaa25be6", last_seen: "2026-12-09"}

	"sha256:19283bc571d4c6ba58f0d55c1a12f1621b9a5f65ce3533b2e119c3e75f11827d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:daab29f727dba269d06fdb973596f87400976984177ecdcd86e6da1ebfe51514", epstein_exposed: "sha256:66a2db34f3cc58c87a90499f887e36126d23b4a6254d48d7b330224cb9ccf8fd"}, key_hash: "sha256:19283bc571d4c6ba58f0d55c1a12f1621b9a5f65ce3533b2e119c3e75f11827d", last_seen: "2026-12-09"}

	"sha256:194821ec39f845844b83f264a0fff92f8ebddbd4bd41383f2ce2e7bbc8fff884": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:99277829b40017bd418cedf0ba430b1c6a1f0d8669b0190cd22d7c22c0437d00", epstein_exposed: "sha256:8c1f29c6f9d06c5c319842cefa799e77eceedeebc2c2ac81d5aca3998b424b8a"}, key_hash: "sha256:194821ec39f845844b83f264a0fff92f8ebddbd4bd41383f2ce2e7bbc8fff884", last_seen: "2026-12-09"}

	"sha256:197ad35c67ef1fc328d872f2709f29dd60947e46fdf762be49bce1f17791e16d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ff6d63c79fd02a480f4ac74ab5476d5aff5416c2ec5b0b81745a7b60423c560c", epstein_exposed: "sha256:b934a72062567fab0bd2af1013e67a991d02267e7e6e32649f22a9f39f216441"}, key_hash: "sha256:197ad35c67ef1fc328d872f2709f29dd60947e46fdf762be49bce1f17791e16d", last_seen: "2026-12-09"}

	"sha256:197b8aa446d01ec28334ae06cfab0794e9be7d8483687ccb12f9c3bede56fa02": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7aac4009d68f5ca76be1d7dc6f48efcfdd80b219becc45331bc83f61daa87fa5", epstein_exposed: "sha256:f7064415d4c9ce147d24fc26625a2eaba9ffebac37e76dfeba9256cd9ebd489d"}, key_hash: "sha256:197b8aa446d01ec28334ae06cfab0794e9be7d8483687ccb12f9c3bede56fa02", last_seen: "2026-12-09"}

	"sha256:19ae120331879ac37d02e36e6ee6d15c40b7f61759140ea34fec63102cf8869f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5"}, key_hash: "sha256:19ae120331879ac37d02e36e6ee6d15c40b7f61759140ea34fec63102cf8869f", last_seen: "2026-12-09"}

	"sha256:19da33e4872e76a5fdd263ece0a65768b148e7424c7a5dc56eb0b5d04e80a36e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e6b1c72264fa0718bf92eea70d2aeda42a45476ad164b94013a9297ebe84925c"}, key_hash: "sha256:19da33e4872e76a5fdd263ece0a65768b148e7424c7a5dc56eb0b5d04e80a36e", last_seen: "2026-12-09"}

	"sha256:19dcfb7d88e96addf807628347bd24c94fa2b37fd81d90c4e69c05ca8e462711": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:13d36983a1f76ee5ec524924871515374ddf73969aaaa142ea5a58d610500fb4", epstein_exposed: "sha256:b27056ef78a330fcae31434ebab6736cdc09bb03d9784e94e53ca08f97f137bd"}, key_hash: "sha256:19dcfb7d88e96addf807628347bd24c94fa2b37fd81d90c4e69c05ca8e462711", last_seen: "2026-12-09"}

	"sha256:1a2cb6d9228dde006d46f23f7db75b753f6c8eeb206d670358a69476c01ecbea": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:1a2cb6d9228dde006d46f23f7db75b753f6c8eeb206d670358a69476c01ecbea", last_seen: "2026-12-09"}

	"sha256:1a4ac69cd716ce7a1d570b4816d62fda072d37eaa48372e7877006d6e8349918": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:cb2cd82302ff41998768c0782ee68a3e70fcd8b7512dd0920f0a289a2753d80f", epstein_exposed: "sha256:ada2388f911ac4a6eb0337464366a51e41db8ef1b7513b3635dcf7f298dc5450"}, key_hash: "sha256:1a4ac69cd716ce7a1d570b4816d62fda072d37eaa48372e7877006d6e8349918", last_seen: "2026-12-09"}

	"sha256:1a75052c76c780afcfc317ddfe2b54433eabf85496cab5cc723769e87042950b": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:1a75052c76c780afcfc317ddfe2b54433eabf85496cab5cc723769e87042950b", last_seen: "2026-12-09"}

	"sha256:1a909c7ffaf666f48e6a994c6bf95366574cffafbec971cff964dbd2e16cc7ec": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3a0c769ad779bd6433eac48cb262719135cdce41631eb6f9376988182b03142b", epstein_exposed: "sha256:1086da91ef665986a98e767540acefcdd523421d2098f1b832cc9473c1cb24bf"}, key_hash: "sha256:1a909c7ffaf666f48e6a994c6bf95366574cffafbec971cff964dbd2e16cc7ec", last_seen: "2026-12-09"}

	"sha256:1a93b47a246764924d0be3403189c7ec1a4d311142c412a541e81b9bbabd9304": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:6a2c4194f416cf0f958e676c093dcb9c88245b21fbc6ae75dc4464c9f3cb331d"}, key_hash: "sha256:1a93b47a246764924d0be3403189c7ec1a4d311142c412a541e81b9bbabd9304", last_seen: "2026-12-09"}

	"sha256:1b156b2f6828fce4d687490690f2d8369a47a9c00ef329675cbf1d5ebe71f109": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:23ab1cd6d8247c43f8f5ef114b24f0e767e91f6478aac83b155cdfed286eace5", epstein_exposed: "sha256:a1625f4140dfc13e7a01ca91b1ddb7495a51ac50baa66dcffd311eb044b9ebea"}, key_hash: "sha256:1b156b2f6828fce4d687490690f2d8369a47a9c00ef329675cbf1d5ebe71f109", last_seen: "2026-12-09"}

	"sha256:1b20d59e5b52b190830fcd3249f088a4a519b19e9e56ba2853cb5e04a8f95998": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:321aae36676b5618115108133188a2b60486dbe77021701040b09c7f8d00785a", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:a87ac19ee94f5298b498d873c9af7799e862a41aaed18e5857582c31c553ed8d"}, key_hash: "sha256:1b20d59e5b52b190830fcd3249f088a4a519b19e9e56ba2853cb5e04a8f95998", last_seen: "2026-12-09"}

	"sha256:1b41c00ada07cf1dd0831baa227b64bd6e6a55674e28c0a86b02bd78ccd8db11": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:fef2b59add15febb14e3d0f0ad54fefd05776a4b09007126e55d03b57d3f94ff"}, key_hash: "sha256:1b41c00ada07cf1dd0831baa227b64bd6e6a55674e28c0a86b02bd78ccd8db11", last_seen: "2026-12-09"}

	"sha256:1b530699601b2a1e90ac9a5769f5f853025250a4e0c91a3821fdf1b221f729a2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:11e1c7d9c2ef41a9552b01b2af22e9fd63dceef2aa08e16e7bbe02dc1f97e7a4", epstein_exposed: "sha256:ad3b681763d4252cc40d7a80b7a7258c4ae7a18f605fc386a2130e2d70ba0fc9"}, key_hash: "sha256:1b530699601b2a1e90ac9a5769f5f853025250a4e0c91a3821fdf1b221f729a2", last_seen: "2026-12-09"}

	"sha256:1b7439a0c3025bdc1980d338cd7611ccce317e46a977597c2ef81a959294ed53": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:50d18753c87c701bb696803a4e32a6c1a4835ca3baca4fe72c266082c9eaef49", epstein_exposed: "sha256:16065a5fd6b94ff366bd2f3390ea41965c92de48fa2060bdffd9a56a461d3cea"}, key_hash: "sha256:1b7439a0c3025bdc1980d338cd7611ccce317e46a977597c2ef81a959294ed53", last_seen: "2026-12-09"}

	"sha256:1b9d376defa7d9a7bb97ab492b4d1041083ebb72aa24a6ebd36f7a38319ebd31": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f2cd5c2b665d61b9c6ee4e970cecb6418424699136ef0330454c1aa0eb367c5c"}, key_hash: "sha256:1b9d376defa7d9a7bb97ab492b4d1041083ebb72aa24a6ebd36f7a38319ebd31", last_seen: "2026-12-09"}

	"sha256:1c39ff792b802652b684719bc4541762d0e37e8c8ef30e3f818e9e1ac1bf7f99": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7984616126fe92cdecdfdb31fc4de97c18426ecac1569a3271408e441ad72662", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:d4fc008e870e830fef3f61c4d632fa70207860e95343b7bf4a601a17504bbc24"}, key_hash: "sha256:1c39ff792b802652b684719bc4541762d0e37e8c8ef30e3f818e9e1ac1bf7f99", last_seen: "2026-12-09"}

	"sha256:1c4e29f472b37871b2647424813a1247c60d0aeebc7808aa21f89d69ae87e7e2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:32e501525ef1df897ec00da7dac52777f5b7309535c9d811111b5ce3dbb09a24", epstein_exposed: "sha256:e85e40ac066ea076e8897ecde4f5475553cab61afd62b629eb731fca8bfc19f6"}, key_hash: "sha256:1c4e29f472b37871b2647424813a1247c60d0aeebc7808aa21f89d69ae87e7e2", last_seen: "2026-12-09"}

	"sha256:1c79aa076dd2df3993dd8dddec7a31f7b2c4ef73a5a4105006b54075791d8617": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a59528d5fb962b7f9cc54038a3f9c9f7e3513c4871e019a5427308e821dc9c7", epstein_exposed: "sha256:e7cbb4db2f143c2f0da80886c21a3507ce7aeb2b90c372a10946d1ee4c760d8a"}, key_hash: "sha256:1c79aa076dd2df3993dd8dddec7a31f7b2c4ef73a5a4105006b54075791d8617", last_seen: "2026-12-09"}

	"sha256:1c7cfc700e25df7c03721c76a0b2923c2a8d453f7f8ec6fd475c88c6d22d9148": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:45dcd967dcd2dfd599b9db9e3498f056b8f904538ce613153b09d1c08df6e84b"}, key_hash: "sha256:1c7cfc700e25df7c03721c76a0b2923c2a8d453f7f8ec6fd475c88c6d22d9148", last_seen: "2026-12-10"}

	"sha256:1ca53e61504c891838efbeb55518f82fd8af289e4fd2c689bdb1c85449b2539f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:eb1336a1107fa41c21927bc91eb4ea59771e5c2f8dbfeb602e8d761bd64b029d", epstein_exposed: "sha256:8954ac3b344bb245c63edd0300b0c40298ed9c220719e26f7aeee3f98c727a72"}, key_hash: "sha256:1ca53e61504c891838efbeb55518f82fd8af289e4fd2c689bdb1c85449b2539f", last_seen: "2026-12-09"}

	"sha256:1cc112618ae3e92d5bed46668db91f4b2bff902c7a46f59a87f2cece216c5b35": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59f801f669c371eff0298e79e1735af4323dc369c9f4a643e7e4852ba8d139c5", epstein_exposed: "sha256:cbda4ec45ef9b5a853d789505e678fcc8f62fb5b4fdc54fdb465f67ae9dff4b2"}, key_hash: "sha256:1cc112618ae3e92d5bed46668db91f4b2bff902c7a46f59a87f2cece216c5b35", last_seen: "2026-12-09"}

	"sha256:1ced9d4994757cd1f565b56e50b80ac9870df928963b26ef7067ed623cef1ba1": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:6b77ea25f3298a0b6a6816563f927c4af09fc2baa6e693cafba3023b45f6903a"}, key_hash: "sha256:1ced9d4994757cd1f565b56e50b80ac9870df928963b26ef7067ed623cef1ba1", last_seen: "2026-12-09"}

	"sha256:1d250f53154629f93cc3a0f7113f935e6023a09924de97944be88f0d6f3780f5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2154d015f4cb3feb4feea0b0567706a5cdb45da3301a08e0538e633a52c48d4a"}, key_hash: "sha256:1d250f53154629f93cc3a0f7113f935e6023a09924de97944be88f0d6f3780f5", last_seen: "2026-12-09"}

	"sha256:1d48b15b618fe31ac8f58e213e3f50593cf3bdf58c734b70bc836fb5c2236740": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d1a5f00b595b2c2139e986008404057d12dd4f91f3b09be3544b3a44a74e7b8", epstein_exposed: "sha256:e16e56ad2d6c9a81cefaae9c5d37c8ed645517bd4b880b064f55df6c56d928ca"}, key_hash: "sha256:1d48b15b618fe31ac8f58e213e3f50593cf3bdf58c734b70bc836fb5c2236740", last_seen: "2026-12-09"}

	"sha256:1dcbb22f58bc93bad1dd502bbb6277d27606042e4bbbd738c8d7bba572c0707d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2144ed7fbdda0fa7fc82219a449788ee1eb22d9d6781e3c7922dc40f507638af", epstein_exposed: "sha256:216299d0a4b7f4f88e0f59a4aaba9e0bc3e6e8c3422ae1a7250cd101b0914ef0"}, key_hash: "sha256:1dcbb22f58bc93bad1dd502bbb6277d27606042e4bbbd738c8d7bba572c0707d", last_seen: "2026-12-09"}

	"sha256:1dcecc9fb4db0bc58cc9d979d248fead631029f2448ebeb4d0d4ecf42aa3c729": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b15b6893e66405d1ba7c54333ed3e88142e4af48e8132b893060244c358c8a80", epstein_exposed: "sha256:b50a39f0d9734dc145a91bc2546d53f98557a53bd79251071e616d8b2817310b"}, key_hash: "sha256:1dcecc9fb4db0bc58cc9d979d248fead631029f2448ebeb4d0d4ecf42aa3c729", last_seen: "2026-12-09"}

	"sha256:1dd3fd097665e7ecba318470222e84d9ec40dc2f7d94a28464c1b8b65393faf6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bfcffcbaaa12c3e9d16d4fc459a4a2d77f17a46ed2badd41ba86708fb165d5b7", epstein_exposed: "sha256:9b1e25303b01b03618527f756e6e9ebb3e58b734dcbcd33509142cce8684ce51"}, key_hash: "sha256:1dd3fd097665e7ecba318470222e84d9ec40dc2f7d94a28464c1b8b65393faf6", last_seen: "2026-12-09"}

	"sha256:1dec186e7df3662230b9832d0980298f240e97da9bef9877b72ed8fd4c476a35": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f966f1a273ca627ad1ac1a37f360ae750d299b617d76d58d0d87f84cda74cf6d"}, key_hash: "sha256:1dec186e7df3662230b9832d0980298f240e97da9bef9877b72ed8fd4c476a35", last_seen: "2026-12-09"}

	"sha256:1e0c0799eee92602c0f5aaaf4183914daa8c1c7eba732f5b329021c7a2640ad4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1d40b6d4705000bf3bfd84d55c0969f129b568229925dc9b5f3d45d2e96da63", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:f65082ef2832b1ca5d87058abc15f0f765e0130315f4d753480558ef263636f1"}, key_hash: "sha256:1e0c0799eee92602c0f5aaaf4183914daa8c1c7eba732f5b329021c7a2640ad4", last_seen: "2026-12-09"}

	"sha256:1e2a8f70cc71aaa062c9b3aa57fcd48e75db7bbf3381562abda3ac14298d0764": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bf45904a74b662dd6e6badb7da023834b262636667dfd773f5d0944510cf8cb3", epstein_exposed: "sha256:9730e43820bb0a374080cea1d2904c1d00e86358c64e16cd9d91246c9bf7c8cc"}, key_hash: "sha256:1e2a8f70cc71aaa062c9b3aa57fcd48e75db7bbf3381562abda3ac14298d0764", last_seen: "2026-12-09"}

	"sha256:1e450a94e964fe8b74def3c2747b1a7fa026a0dad17bfd18576029a7e8c042df": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2807d9c727e8dff0f98c57155f89d7cc2012250c5736e316fb099dc8dd61c610"}, key_hash: "sha256:1e450a94e964fe8b74def3c2747b1a7fa026a0dad17bfd18576029a7e8c042df", last_seen: "2026-12-09"}

	"sha256:1e8d37956a00f2e4161274dcfbb6da56baa12327c661af5440ad4438023d776c": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:71526bd1200fd22ea480f8f47768ff4badcb348bb85e27aa6974fd6c28f5c556"}, key_hash: "sha256:1e8d37956a00f2e4161274dcfbb6da56baa12327c661af5440ad4438023d776c", last_seen: "2026-12-10"}

	"sha256:1eb4638a58dbd955af88ae128ff204deab3eef56325614700db90d9c6db08129": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09cc310300733a11d008d3fbf30eef7d914790d2668a66f3a7758f18e2333400", epstein_exposed: "sha256:21d2b300ebce060a37917dd9a25c4f017f4a74c01c516afc8454e286d2b4464e"}, key_hash: "sha256:1eb4638a58dbd955af88ae128ff204deab3eef56325614700db90d9c6db08129", last_seen: "2026-12-09"}

	"sha256:1ebcc120079ee7ef4a1f76f3885de6c63148c0a71ebf298b38e4f04dd92eb653": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5d0752e04c419306f55f36aec0c5c77a8a8a441a73aebb8a1aea2b6c3e48c54b", epstein_exposed: "sha256:f208303f4799fd4250d173f28a58473921776884eaa9ec4342e3b040e2dc2802"}, key_hash: "sha256:1ebcc120079ee7ef4a1f76f3885de6c63148c0a71ebf298b38e4f04dd92eb653", last_seen: "2026-12-09"}

	"sha256:1f28f0dbae8d717b71d9b15e456c392b742b5d491b9731b3f603dda5f431ef53": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4ee19f6d37e7664e15de586b6886d5df15b21ea1d86df328b1656ede72ac45d6"}, key_hash: "sha256:1f28f0dbae8d717b71d9b15e456c392b742b5d491b9731b3f603dda5f431ef53", last_seen: "2026-12-09"}

	"sha256:1f417fb7ed48616fa60623c51da61a88c3decb61405db84621f2b26f00a72168": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:894525684967a83d73275924212839b6164ea5636cf6391e72912abf578197f8"}, key_hash: "sha256:1f417fb7ed48616fa60623c51da61a88c3decb61405db84621f2b26f00a72168", last_seen: "2026-12-09"}

	"sha256:1f4251e5259c1912a4f95139fa9974f83fbf72fb38b5c437a3923c89a989d24b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:f2b9c4eab896040e1ad905624b5873d28756a55e03d96b3f40aa02000d5dd033"}, key_hash: "sha256:1f4251e5259c1912a4f95139fa9974f83fbf72fb38b5c437a3923c89a989d24b", last_seen: "2026-12-09"}

	"sha256:1f6656b9987843a0012b148fb0be3a27794795f41002230a972cb308aaeca1d3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:40c63228482a9f8364c828871197b3e14e3a1927a305e7b82bba07b4634ea7e5", epstein_exposed: "sha256:97cd9a5c40d005954b2ae67f69c4406b4967f6bfa8f5f1b9d8581a19e48dad72"}, key_hash: "sha256:1f6656b9987843a0012b148fb0be3a27794795f41002230a972cb308aaeca1d3", last_seen: "2026-12-09"}

	"sha256:1f6744711a5e51fefa6250dcdd8589c0e80800a157afb3a289a0a141032889bd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b2c085aa7db597cffaa10124f9f515ba7b9dc2ba0d57adbdcc02c0ca0ceedce8", epstein_exposed: "sha256:0349937d248c7f0af64b0951f04ff9222536e385dfc61e4a63c6534ea22a3a4f"}, key_hash: "sha256:1f6744711a5e51fefa6250dcdd8589c0e80800a157afb3a289a0a141032889bd", last_seen: "2026-12-09"}

	"sha256:1f6a812c65d3bd8d2d74f908b0fb11472b8d06eaf2768d0e0d0c13e295455a8a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5d25a50c6cbb4e8406c9ef0ecff6c6c65731a9bef526251180d423df29c68f23"}, key_hash: "sha256:1f6a812c65d3bd8d2d74f908b0fb11472b8d06eaf2768d0e0d0c13e295455a8a", last_seen: "2026-12-09"}

	"sha256:1f74195ec333a2cdcc4c95ddc6b47ed2514fe1326ff1716d6d057ce38eda7dce": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d99b57ba14786450b50bcdad487459efad8ca064b960e3f57d582dc0b1779f62", epstein_exposed: "sha256:35a290e2a57ec403c0819f38c0ace27f33a0bdf6842fe80c845bec2af077e9ac"}, key_hash: "sha256:1f74195ec333a2cdcc4c95ddc6b47ed2514fe1326ff1716d6d057ce38eda7dce", last_seen: "2026-12-09"}

	"sha256:2006dd3a8b29ed79743ba9c0a51ac382ef806d5efde8fe5c0a7b1a2aab801cba": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8e18cd85cd606178ea1dc3a511711cc6402ebe6360d91c8324c2e33440e44e79", epstein_exposed: "sha256:2f5bd5ebfceef21f702efaee487dc724619957169a7205a18fb1721f7bf72271"}, key_hash: "sha256:2006dd3a8b29ed79743ba9c0a51ac382ef806d5efde8fe5c0a7b1a2aab801cba", last_seen: "2026-12-09"}

	"sha256:2082540c407f38583cf41676cad3c5c9514615ba9bf882f40e94dff0f72a8f37": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d751ff78c8c7f3ed924e4e07dbf42c1236e8e4f14385319ff0b48bbf8f8d11f8"}, key_hash: "sha256:2082540c407f38583cf41676cad3c5c9514615ba9bf882f40e94dff0f72a8f37", last_seen: "2026-12-09"}

	"sha256:20c7ddcb543b50d01f9268a5eee4044a1c850d3d02da19dae6e65a02e8d05f31": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:00dd6e36207b50d2106731fe8bd7ed474720d26d75848dc44990fc17b6a725a7"}, key_hash: "sha256:20c7ddcb543b50d01f9268a5eee4044a1c850d3d02da19dae6e65a02e8d05f31", last_seen: "2026-12-09"}

	"sha256:20f231b468c737be8b381d628044bafc5d3b6ced5a4f4cd2b349947f5a77576e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a2dcd752539406dd188d72217ac59dd06c7ba3bfa557350e7f013ae1f95d8f38", epstein_exposed: "sha256:9adebb5c15288d8f52de4cfac8b8a98aca90716c44c8edf380e400688f1a09d2"}, key_hash: "sha256:20f231b468c737be8b381d628044bafc5d3b6ced5a4f4cd2b349947f5a77576e", last_seen: "2026-12-09"}

	"sha256:212e9eb318c740e3bba031e9045a3accbd0ccef2349fbafa25b2bf968c18e9d4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b9190d8eab36206e71691ad992106d1ad7a958e14eb36266ce207d27b4058fdd", epstein_exposed: "sha256:ec5a359ec0332976610da92c61182fbaef6198f914ca7ebb6b31e97a2762af82"}, key_hash: "sha256:212e9eb318c740e3bba031e9045a3accbd0ccef2349fbafa25b2bf968c18e9d4", last_seen: "2026-12-09"}

	"sha256:214c7831535019fa736d96d6c721b0413da686f631d2fd0d82136262a50a5a0b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2a4087ea74014732e1615513f875d4ceda7ae85a24812dfe26865cf681ce6718", epstein_exposed: "sha256:5e61e456815df638187faa0aa13b31ba791ad197ebf9fc0ec6cb899ebb60d804"}, key_hash: "sha256:214c7831535019fa736d96d6c721b0413da686f631d2fd0d82136262a50a5a0b", last_seen: "2026-12-09"}

	"sha256:2155a8bc411900892d2d4a07d8f1a1a334b52edb949c7659e90ca67368ac8269": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:2155a8bc411900892d2d4a07d8f1a1a334b52edb949c7659e90ca67368ac8269", last_seen: "2026-12-09"}

	"sha256:21a518ad7fa291783dfb021c62e5e58575a52e919bf293f81e823d7bb9a1041c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:02042385bed9c7f19e6bd85cb1afafcaf5c18ddaa4ce581e9aace43cc55dc208"}, key_hash: "sha256:21a518ad7fa291783dfb021c62e5e58575a52e919bf293f81e823d7bb9a1041c", last_seen: "2026-12-09"}

	"sha256:21ed9a2abdd103f2caa992c0a7fd497b1e9699fb279c0cce32a8f79f514ccf8d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:c7880bdd51571fe3f17d619845e2a509c9164318df5440d56ce65c35bac89dd7"}, key_hash: "sha256:21ed9a2abdd103f2caa992c0a7fd497b1e9699fb279c0cce32a8f79f514ccf8d", last_seen: "2026-12-09"}

	"sha256:221ccc9425532f9216e07ef96d0aafec03ad32d4b5b24d9ee9d15700f56e5e0f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d90a3d3456cbf12ee644680070e436d4aed88cf0912e4efc46af3ae36be1196a", epstein_exposed: "sha256:9c845895aa63a154cfe58e959cc7ae3271a476584d0939c18d3feeb7ca49f603"}, key_hash: "sha256:221ccc9425532f9216e07ef96d0aafec03ad32d4b5b24d9ee9d15700f56e5e0f", last_seen: "2026-12-09"}

	"sha256:222ea1cb0dc9759bf0064affc37c578480f4e771d1ef32adbc9db569d0875f3c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59f801f669c371eff0298e79e1735af4323dc369c9f4a643e7e4852ba8d139c5", epstein_exposed: "sha256:f4a6c0e0ae565174e5643c8ddb908340f88b9370d4eaa38e2b2acde660cbe5d2"}, key_hash: "sha256:222ea1cb0dc9759bf0064affc37c578480f4e771d1ef32adbc9db569d0875f3c", last_seen: "2026-12-09"}

	"sha256:225247bb121a30b102e05e150551ec3818885cac088b3e68786f3e0e8fd1c1c8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:89f9ae33daff94c965aee3dda22a590abe8c0fdf03cc7fe45c9ef040f3c2f062", epstein_exposed: "sha256:c99b912e17625d63ac56d5e921ab1e27b39cca5b4e74c9c0757157596958e2be"}, key_hash: "sha256:225247bb121a30b102e05e150551ec3818885cac088b3e68786f3e0e8fd1c1c8", last_seen: "2026-12-09"}

	"sha256:2259000ebec847c5ad1ea7e875588b1dc042a9f50554c9438661ff3a020706f7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d52ab2cf017fc50659d4abaeaaba1eb7683c15c0c5744a7a2e7ea74c0618e0b0"}, key_hash: "sha256:2259000ebec847c5ad1ea7e875588b1dc042a9f50554c9438661ff3a020706f7", last_seen: "2026-12-09"}

	"sha256:22acc75caf0ccc821638618724b4cb8eb80fa1d8ae42d2b6ba4bef7bd336fab8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:2e3d8d270843a998ffc1b8780b8e09cbda4e709deec17ee1c7afd683b196f0ae"}, key_hash: "sha256:22acc75caf0ccc821638618724b4cb8eb80fa1d8ae42d2b6ba4bef7bd336fab8", last_seen: "2026-12-09"}

	"sha256:22d88a68bcb54987fcd6665c447150ec40fc7bc4571215972e9c8b7b77f688a9": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:216b7e214e571ceae87d6d52b08c5c3189f00d12f7fc03c41ed91c5fdbc3300f"}, key_hash: "sha256:22d88a68bcb54987fcd6665c447150ec40fc7bc4571215972e9c8b7b77f688a9", last_seen: "2026-12-09"}

	"sha256:2339d3b096efbf03b9795dd70ab2b679b5610b3db5df3a4faaeeb82c0f325a0b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dfc308abdab9250260d75ceb55c841ddecea1be7d069c4c490007a3e5dc1a484", epstein_exposed: "sha256:7682510feefa993557ab489ea73abd1133c44283d6f7aff9bbfc17cd815660c6"}, key_hash: "sha256:2339d3b096efbf03b9795dd70ab2b679b5610b3db5df3a4faaeeb82c0f325a0b", last_seen: "2026-12-09"}

	"sha256:23865f58f89e6755c68d946d8c09aca1de0019e92ebbfe79c6fb897c719cbdc0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:780a56fda43d4e00e4db43c6afbdc68b9562d46a731220f8a846f5948ce9ad8e"}, key_hash: "sha256:23865f58f89e6755c68d946d8c09aca1de0019e92ebbfe79c6fb897c719cbdc0", last_seen: "2026-12-09"}

	"sha256:23e6452c9081745e4ed3e7baf842c7c315b3d525ad3c3729a4fa4f9ac7dd4ac0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:43da6364992c81b8115a741bff3ffe06f3608e61afeac262b991cfa6aa88c6e9", epstein_exposed: "sha256:cee071e5f716f6c3fa59d5b5215f92228aa8dd2e9160b6310eee9c7ba60a6a3b"}, key_hash: "sha256:23e6452c9081745e4ed3e7baf842c7c315b3d525ad3c3729a4fa4f9ac7dd4ac0", last_seen: "2026-12-09"}

	"sha256:2432b7136ec69df6b34b571346ca7e04cb3a1dfa9482181ddc5f9209d3dbc870": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9d318e2c1a2ce60a662663cbef4424d0937ce77d1ebc831acc78aafe4ae47946", epstein_exposed: "sha256:5b0f496855a55489415d48f2754aed2a9447b02104651bf7982d29a569871512"}, key_hash: "sha256:2432b7136ec69df6b34b571346ca7e04cb3a1dfa9482181ddc5f9209d3dbc870", last_seen: "2026-12-09"}

	"sha256:24bf4172b8dedbff6299ea3678c50d4e207f7c8d071f12d0721b3280bd1d5443": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d1a5f00b595b2c2139e986008404057d12dd4f91f3b09be3544b3a44a74e7b8", epstein_exposed: "sha256:e1e206908e063394aa8c74399a118a2dc3a456318c410bbf8a95a5d15bbf8d85"}, key_hash: "sha256:24bf4172b8dedbff6299ea3678c50d4e207f7c8d071f12d0721b3280bd1d5443", last_seen: "2026-12-09"}

	"sha256:24c460046b4898ca561555eefaa01bef33ad2f48f40776a78180edfa64f5eb43": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b35d115aae1e1d12689eafc3911a38bf29d2e95db41e71d5e5193734dcb7a64f", epstein_exposed: "sha256:f61c7aad76b70db59de0015172ae580ccf4e9083065c377894342c7155667f0f"}, key_hash: "sha256:24c460046b4898ca561555eefaa01bef33ad2f48f40776a78180edfa64f5eb43", last_seen: "2026-12-09"}

	"sha256:24e17a4aa07425cd8b9acc760733e61a7e439fd57264d29295ec82f3f7852b1a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:49844fc57c6f6478a6d62c24b2509780b21a04e0a8935cf750fcb0f5dd0f5a0b", epstein_exposed: "sha256:9b66cae85f4bff06edbeb828e8f610970bc1c5051f98615d34556efbfd19dff1"}, key_hash: "sha256:24e17a4aa07425cd8b9acc760733e61a7e439fd57264d29295ec82f3f7852b1a", last_seen: "2026-12-09"}

	"sha256:252eb58d2e2fd67f17f42eb7973ad3352382f54a3c5dbb36f7469fdcb44dcd52": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:252eb58d2e2fd67f17f42eb7973ad3352382f54a3c5dbb36f7469fdcb44dcd52", last_seen: "2026-12-10"}

	"sha256:254412bf48dcb4aa4f1d80d31035c932291b25ae1cfbd3764e5a3bdd81dadf24": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7a1d45370049e95e73c4fa6d28c9e13baa3e9a037f517a481893952682b71506", epstein_exposed: "sha256:2823d115425fc705ff26d81719a87917323489d61b534016bf4a84a4822a96a5"}, key_hash: "sha256:254412bf48dcb4aa4f1d80d31035c932291b25ae1cfbd3764e5a3bdd81dadf24", last_seen: "2026-12-09"}

	"sha256:2544df0fb751d4cf91f7e97fe7712c3c6ecff7170e950eddb646d81cb783b3b9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:27023c3713c38da3e764aa1c1fd9adaa002cbbcc55f8003dc9189afea2127ba1", "doc:house_oversight": "sha256:14dbf162be46c8644538c5daa455c0268fc0651b96ada0dcf262477571d9b00f", epstein_exposed: "sha256:e402a0c60d767dcaccb21591860f2c2e226f0fd0881fda9f38552a4372c03e27"}, key_hash: "sha256:2544df0fb751d4cf91f7e97fe7712c3c6ecff7170e950eddb646d81cb783b3b9", last_seen: "2026-12-09"}

	"sha256:2550b059029f246a3c5a6bc9123bbff3984db0abda7a4c17905285e9ef5a25ce": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:92a647c0aca72ce837af486d2e933d373b80b3fc5a159f450c77f4652b59bc69", epstein_exposed: "sha256:b0dcea662b16121d1ec9505b531f5f651f3994ce77110b5d79cc220fa58927d6"}, key_hash: "sha256:2550b059029f246a3c5a6bc9123bbff3984db0abda7a4c17905285e9ef5a25ce", last_seen: "2026-12-09"}

	"sha256:25c3e5c1eeb522de20ed2f8f524962b98fcf6d3784c82e72490af834f9358f84": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1e4688eb687e41a4a4fdb6b54baa9c53a5430c1de05ab9d8fdc4074e99204ad3", epstein_exposed: "sha256:c1246c0dee1bab835b5811dfba73a73f51d4242ea2dfecf0463cf1499d18dfe2"}, key_hash: "sha256:25c3e5c1eeb522de20ed2f8f524962b98fcf6d3784c82e72490af834f9358f84", last_seen: "2026-12-09"}

	"sha256:260ece26f2dbc6c79a36164f454d7f0ee60bb4d8e2fe29d8a2a6a1f291fe0858": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f2e4d4fcffef33899c6d444de200010a3381a3b4bdee9c87a273d40db21b478c", epstein_exposed: "sha256:26c212e129fc4a66945ab3caaa3e615da69ada09b5bc98a6e678b4ca160ed3c6"}, key_hash: "sha256:260ece26f2dbc6c79a36164f454d7f0ee60bb4d8e2fe29d8a2a6a1f291fe0858", last_seen: "2026-12-09"}

	"sha256:262dcd1376c4ba7a6c2ce21da07eeaf9ecbb6d91352969fa97534bde99bbab69": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4320a1038a7d5c2508e7ba573f694698cc3459a38fc7de7c8e68f749830f2a1d"}, key_hash: "sha256:262dcd1376c4ba7a6c2ce21da07eeaf9ecbb6d91352969fa97534bde99bbab69", last_seen: "2026-12-09"}

	"sha256:267d03b81393befdfd5338467cd5fbbe01de6c006b89b5f893afb0917c04af1c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7d114eda99112a1b72016c9579f4f50b085dd0e78456e8ae6cf73334e420b71f"}, key_hash: "sha256:267d03b81393befdfd5338467cd5fbbe01de6c006b89b5f893afb0917c04af1c", last_seen: "2026-12-09"}

	"sha256:268dffae496d04e9e9b41a68c9b6bef61253a02ba63caa1ca49d0c87b15baaf0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5cc07ae4fc8e68ab9848392afc026ad0cc7563ce6fc437b77655a5f29cbab06b", epstein_exposed: "sha256:24627cd1969e8556eb8c67b39019e21e957d115180357ffc0dac4088757ccefc"}, key_hash: "sha256:268dffae496d04e9e9b41a68c9b6bef61253a02ba63caa1ca49d0c87b15baaf0", last_seen: "2026-12-09"}

	"sha256:269c6a54106fba337f3a0b63bba96dd67accc147363aaa54c25c62c28d1a51ff": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7f7d03a1c9dd840db93482938251322898a47d1fc93e1de6ce8952909728e22f", epstein_exposed: "sha256:9e0df3080a30e949e8978d0b73a53c31b872a81c6c784288f3f009ae2d5d4c82"}, key_hash: "sha256:269c6a54106fba337f3a0b63bba96dd67accc147363aaa54c25c62c28d1a51ff", last_seen: "2026-12-09"}

	"sha256:26a67c94b9d627c3ad0038f9d03adce4c818a4059a236fa39141145549fa148f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:593c51700e18a8a762cad1362229507477b65d5df6432b9ee91e29c4281f5f8c"}, key_hash: "sha256:26a67c94b9d627c3ad0038f9d03adce4c818a4059a236fa39141145549fa148f", last_seen: "2026-12-09"}

	"sha256:26aade1ad43dc5c3c037edeb4d95eed32ce3cd37f853c347b0c6081ea2b634b3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5a03db88954e4c3789fdd04de248ffe8ff5048b90417fba5e615421cfe865926"}, key_hash: "sha256:26aade1ad43dc5c3c037edeb4d95eed32ce3cd37f853c347b0c6081ea2b634b3", last_seen: "2026-12-09"}

	"sha256:26be4c06d01695a6cbf6cb81e7bb4a0a46f5e23597257b640c4cfc8ba732ebac": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a23109abbba217d0a87d19849d76ae8bc0812ab2a8248f6712fc01646718104f", epstein_exposed: "sha256:484db3e1ff7c6958f5de3b88d803b7ecaeda0dadc736b3fd35ecf10234eff455"}, key_hash: "sha256:26be4c06d01695a6cbf6cb81e7bb4a0a46f5e23597257b640c4cfc8ba732ebac", last_seen: "2026-12-09"}

	"sha256:26c7ce9979b157fb62fefb885cae7b8e5604003770a62d1f5a68d729197479b6": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:725dfe0439467e7a0322920343b03821473e5a4595e38a8516a0e86ce86263ab"}, key_hash: "sha256:26c7ce9979b157fb62fefb885cae7b8e5604003770a62d1f5a68d729197479b6", last_seen: "2026-12-09"}

	"sha256:2717abae7062f7e80a836eec5a5f54fa0573acce55291c5d4d07039c72268087": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1e0ab53ef1455afad25132a3394a0b223461c64d411f2f8b5fce70f288183428", epstein_exposed: "sha256:a8a936fb6f35534f957761150da727149b541579920815a5f29e9f0b9e606bae"}, key_hash: "sha256:2717abae7062f7e80a836eec5a5f54fa0573acce55291c5d4d07039c72268087", last_seen: "2026-12-09"}

	"sha256:272066d8b23d8ccec021914cd50df628e67cc2a4613ebf45c4d3fc305d83c162": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:985a3addaffd33143b2706b8192744af5677c8cc496ae489048a270b6a33e6b2", epstein_exposed: "sha256:fda5696be656e58e9134d713e24536fb385326e0b9e586ccc9d72ecdae7bc01c"}, key_hash: "sha256:272066d8b23d8ccec021914cd50df628e67cc2a4613ebf45c4d3fc305d83c162", last_seen: "2026-12-09"}

	"sha256:2728e651197f79eeef22b0c0e173b790e583023706c225bdf8cf624dbdbbd544": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:2728e651197f79eeef22b0c0e173b790e583023706c225bdf8cf624dbdbbd544", last_seen: "2026-12-09"}

	"sha256:275a826c9f24a65e10d2a47e079b1fb06e99c80bbe5d7e140b6950eec76eb437": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:986be8efabfb0bca25af866867d6888fe5193222313907a3be9341f447e966aa"}, key_hash: "sha256:275a826c9f24a65e10d2a47e079b1fb06e99c80bbe5d7e140b6950eec76eb437", last_seen: "2026-12-09"}

	"sha256:2784f6c22785b0301284034836b161c4f3693322d8be0e4177cf82f23768f62f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2507669c7a0e1625d1988fe6f2edc603960b6001a405c6eb0a1f42c8a29761dc"}, key_hash: "sha256:2784f6c22785b0301284034836b161c4f3693322d8be0e4177cf82f23768f62f", last_seen: "2026-12-09"}

	"sha256:278c3543b46badeba46a65d7251d5cd2d2e75278f63de81fa93576658c2b9581": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9156cac853a3b3457051c98264809e9c86249f4ba98fca29e921341dba24afc3", epstein_exposed: "sha256:bd451b4d2fbf0cfca76cbcda61ae8c28db334adddbaeb5f5e0866ee2820a05ec"}, key_hash: "sha256:278c3543b46badeba46a65d7251d5cd2d2e75278f63de81fa93576658c2b9581", last_seen: "2026-12-09"}

	"sha256:2790aa42d3b56a3b23ded1448e257750ea0dee39db4e1d717e4a50bf28a04574": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ee3d968ad7473a9d27b0dc1333618c1e88b202815d6d14b9ad9ad995e5a32434"}, key_hash: "sha256:2790aa42d3b56a3b23ded1448e257750ea0dee39db4e1d717e4a50bf28a04574", last_seen: "2026-12-09"}

	"sha256:279a6cce90976d469d75b58d29d4229d6234577d083ccf04164f2eaaf8cef043": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:279a6cce90976d469d75b58d29d4229d6234577d083ccf04164f2eaaf8cef043", last_seen: "2026-12-09"}

	"sha256:27df3cae704fb07b2eb019a3db130b71dbf149a60a5b7339fea17eee88186420": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:65ecd46400cbb8078809948f654501c26454c11e7f3101a22a10a5d91e48145b", epstein_exposed: "sha256:15713270e1c603e7ecec4403da0d58b67f68b77981e2ea366b29e317a53d864d"}, key_hash: "sha256:27df3cae704fb07b2eb019a3db130b71dbf149a60a5b7339fea17eee88186420", last_seen: "2026-12-09"}

	"sha256:27f4228174a1e9a04d58cbe1230f8b0a9544973ab156b71590c42707ae1f8981": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bfb60a7bb869c0c55558898cdb5418f3e7422286f25e31c07141a15692f30558", epstein_exposed: "sha256:b759e7ebbdb27a56afc6b3970fd602b228a06845e1c1c151d424fb3e339a7385"}, key_hash: "sha256:27f4228174a1e9a04d58cbe1230f8b0a9544973ab156b71590c42707ae1f8981", last_seen: "2026-12-09"}

	"sha256:2808eabca877485eb674104fa70e4ca2c133f0099283c30d56b31402ebaa1053": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5499f411177b0664cf47de1b37601f692d2331020d4f27e4486c3a00315fc8a9"}, key_hash: "sha256:2808eabca877485eb674104fa70e4ca2c133f0099283c30d56b31402ebaa1053", last_seen: "2026-12-09"}

	"sha256:2814731904da310a700656a5d7e99904eed8af9080a3b617a48fd2d493c604db": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:2814731904da310a700656a5d7e99904eed8af9080a3b617a48fd2d493c604db", last_seen: "2026-12-09"}

	"sha256:283012efeadcc3e19daababa514eedd3d51d903b14a7519cb4332c368f9cd34a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:983bb1ec82f400b2393aec193b2c7c16c8770a3c8a2faadbfb20c64f86d020dd", epstein_exposed: "sha256:88e511faf562e42bbd7274c5f4ec151a347a6435435e0b76ade6d36dc3c33ce8"}, key_hash: "sha256:283012efeadcc3e19daababa514eedd3d51d903b14a7519cb4332c368f9cd34a", last_seen: "2026-12-09"}

	"sha256:286ab0af7c9d509162295938e080b6c9e166f5f6c53c6d9fab67f70a5c7152e3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:48c24f7cc29f6e75933b315c3c21f9ec4fec24d140a20ba36c293933bdcbdddf", epstein_exposed: "sha256:5d6e829937fb7eadb7e5f5faadd27c12f39b627b073c05da28eb79f14cc5bff9"}, key_hash: "sha256:286ab0af7c9d509162295938e080b6c9e166f5f6c53c6d9fab67f70a5c7152e3", last_seen: "2026-12-09"}

	"sha256:28f1867a79ac468e4386716c50cc3ff48cbca14865efad47f8edcc18805cd14b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:030dfd736fd20ec26ea36612dbed1663e39265d1146331feb76d9c51fad047ab", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:1f9c2e6724f96c8c5c48460a00f3d077e6538b8761e9edf87a197f3e3da62588"}, key_hash: "sha256:28f1867a79ac468e4386716c50cc3ff48cbca14865efad47f8edcc18805cd14b", last_seen: "2026-12-09"}

	"sha256:2903d557be1bda7631496fc00369418efa6271a28e81e945cd776620910c4db3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9ed32f8eb4042053043e8cfdd8238fae5cd0af099a074f74bb95eb4ef4bd5c99", "doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:0135fcf3fc26b6ecb25739b8e4f10e38396a2db0077c76ae5b3e48aefd52b170"}, key_hash: "sha256:2903d557be1bda7631496fc00369418efa6271a28e81e945cd776620910c4db3", last_seen: "2026-12-09"}

	"sha256:294f57ef9e82ddd923c911a3c9a81b975dfbe5b2bcdb07b5503ec988bc02776b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:44adb5498f10f4e3dcfadf7991c42e9359765ad5911de23b8b4c4204b732d6ba"}, key_hash: "sha256:294f57ef9e82ddd923c911a3c9a81b975dfbe5b2bcdb07b5503ec988bc02776b", last_seen: "2026-12-09"}

	"sha256:29ad10eb8f774fbfcd51dcbe4c1bab832fa5ef2a0c06b908d4da68864e80bf71": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:33f85a60fc2471e5f5906c68fdd1ec032da52d018c99409660f217d844e70599", epstein_exposed: "sha256:db936ad8df857695259c20b102d019b0dcd5b400ab37927b58a33c22fd7ade55"}, key_hash: "sha256:29ad10eb8f774fbfcd51dcbe4c1bab832fa5ef2a0c06b908d4da68864e80bf71", last_seen: "2026-12-09"}

	"sha256:29b429879da13c8e747084cfb5eff0f37bc3ca26d4e4463565854c42fda3817e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b993ece3a41ab5bfd12bdef0616541e522d618f255d248828ce0d08e7f8e8309", epstein_exposed: "sha256:40b3ce3d67d194d4bf4fb636429b0ceedeccb4786e45eb205189d2754a8dc32e"}, key_hash: "sha256:29b429879da13c8e747084cfb5eff0f37bc3ca26d4e4463565854c42fda3817e", last_seen: "2026-12-09"}

	"sha256:29c16d3d442494790d3b5fd9ae1fd622f8f476d0ad5086697381dac9129ce40f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b83dc0f7970f66d578bf52a45c46fc40322063319659dba3f438c86aa98a5e32"}, key_hash: "sha256:29c16d3d442494790d3b5fd9ae1fd622f8f476d0ad5086697381dac9129ce40f", last_seen: "2026-12-09"}

	"sha256:2a3fad3686abf8f7fdfa799bdcedfe4d1a2fbb5ea4779bb1f2bc36adbdcf01d0": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:2a3fad3686abf8f7fdfa799bdcedfe4d1a2fbb5ea4779bb1f2bc36adbdcf01d0", last_seen: "2026-12-10"}

	"sha256:2a92836834683699f9a8a53ef9033fe15433ace1cf4fdcdf75aa3d2728f43764": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:d0f1e5566e661a64287bb2b0b51a4e39e4c358b70fb764ba6731339a6752e0ef"}, key_hash: "sha256:2a92836834683699f9a8a53ef9033fe15433ace1cf4fdcdf75aa3d2728f43764", last_seen: "2026-12-09"}

	"sha256:2a982dcd9d4ffff7b81cfaee4489bda73c8f7a7848562c887b9e0a355363c079": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6c2a31c6d54ca24cc5bba4d1dea8c814ea9de6933079bcad954505fa0e7a454a", epstein_exposed: "sha256:73707ba57feec850a7f08306f12f8d4f23a64a9cebd38328a3f02c63cddf1a41"}, key_hash: "sha256:2a982dcd9d4ffff7b81cfaee4489bda73c8f7a7848562c887b9e0a355363c079", last_seen: "2026-12-09"}

	"sha256:2aa07f362ecd7ddacf0f029c883ef44aa3146339e60be9014e82cf363eeb28d4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b4bd8d9c138f7ba78c2e73d30f44c93382fdab495df85810f57585b60a484c9e", epstein_exposed: "sha256:fe5b09892d70c26147d1143021f68799c0e8481f136370e1d5db32835af4c797"}, key_hash: "sha256:2aa07f362ecd7ddacf0f029c883ef44aa3146339e60be9014e82cf363eeb28d4", last_seen: "2026-12-09"}

	"sha256:2b12b4576d2cd658800d2d79b7dc5454938afcbb3df3cf569ed641ae9cc9f688": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9f0a56723cf435972af1082c390750e173bc546c80558a55e646df9529475d79", epstein_exposed: "sha256:ba2d69454902952d8eba2de39bbcd7c10f2d867050bf9f43ced0d2453762bee2"}, key_hash: "sha256:2b12b4576d2cd658800d2d79b7dc5454938afcbb3df3cf569ed641ae9cc9f688", last_seen: "2026-12-09"}

	"sha256:2b1b0125261189435d3b0977eca11255e89f7d48b2da67e11515883204f9b03f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:0640e537b49ccc150660374a8f00f24000b2e0958e27e6c09d6f00b5b6841077"}, key_hash: "sha256:2b1b0125261189435d3b0977eca11255e89f7d48b2da67e11515883204f9b03f", last_seen: "2026-12-09"}

	"sha256:2b26c75b56f8fb0de47006a25d557ab42f79ee3432de162f23bdf01fe7aca409": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:24fbdb7bb37be624a268dc88d20cf778932cd9fc06ba36005f2d690f86aa0991"}, key_hash: "sha256:2b26c75b56f8fb0de47006a25d557ab42f79ee3432de162f23bdf01fe7aca409", last_seen: "2026-12-09"}

	"sha256:2ba7bdde350e02ee6ef5458d6a6563892f2d3462bacc5d50c6a6467aa70f3ca9": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", "doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:2ba7bdde350e02ee6ef5458d6a6563892f2d3462bacc5d50c6a6467aa70f3ca9", last_seen: "2026-12-10"}

	"sha256:2bb010145d859bf54e06354965ccd68a8264e96b274ed7729f22143d18b615ae": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ca7436c7fce9532ebec461239d428997de464c02b47cd60755020f05d18ed305"}, key_hash: "sha256:2bb010145d859bf54e06354965ccd68a8264e96b274ed7729f22143d18b615ae", last_seen: "2026-12-09"}

	"sha256:2bbd48f180b533b3019c91bad127187c2891b36521b80ec6ed01b2c4a1e1952f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2ca005d2a44424481b60db29ab23eb1cb4c8c6e2672304885002e19299e1e096"}, key_hash: "sha256:2bbd48f180b533b3019c91bad127187c2891b36521b80ec6ed01b2c4a1e1952f", last_seen: "2026-12-09"}

	"sha256:2bec6f94efa7a810b1df85e48e3b5153d100a9ec2b804f9927cf7577ed1439ea": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:16dbd2c5e1e35d3d90c8822f59450d966ef6e3ac0cced3981107be9f6c08fce8", "doc:house_oversight": "sha256:73d748da8a0ae3079acd337d65877c765d8f953a40344f1dbae763248bb86641", epstein_exposed: "sha256:eb20a24216abe6f55944c574cce04e1dd8fcd9e0947013b9a9aabe761dbf8de7"}, key_hash: "sha256:2bec6f94efa7a810b1df85e48e3b5153d100a9ec2b804f9927cf7577ed1439ea", last_seen: "2026-12-09"}

	"sha256:2c0ca53eb707d34fc2f8cd12b0426f294fbfe250fbbc06036dd1794b6c65958d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0beb6bc898c2e0a19be6f06b1ed007eef50ec9e4b1de441d2ebafc20b868e77d", epstein_exposed: "sha256:e7d21c6b0ef8aed39aacbe2432d01aba4ba458d384c192e72b1238384a209c89"}, key_hash: "sha256:2c0ca53eb707d34fc2f8cd12b0426f294fbfe250fbbc06036dd1794b6c65958d", last_seen: "2026-12-09"}

	"sha256:2c1b4552f3d10b9427377915177bf90b814c8792adcbef0ebccf76721e898ccc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c13cf0fc7264fda29772cf2991fc44d92f7b51ea83a71fdc3fca8ef7a33234dd", epstein_exposed: "sha256:ed2bbe4431c59a47eeca99f0b65fbe38497b909ac7aadadb60111d055d0f00cd"}, key_hash: "sha256:2c1b4552f3d10b9427377915177bf90b814c8792adcbef0ebccf76721e898ccc", last_seen: "2026-12-09"}

	"sha256:2c1e953a971b0e8472c51beb413af7ea819e0ef8fce939c0e5dea68693363df8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6eed2bf7a477917b1b13b1711ff5eae43fb406f44138f0290e7416f27dcd8a80"}, key_hash: "sha256:2c1e953a971b0e8472c51beb413af7ea819e0ef8fce939c0e5dea68693363df8", last_seen: "2026-12-09"}

	"sha256:2c995ec853b974072c903e5e75a3ea5772634b15eaef43224c4e4f4a60eff2be": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e982cfd0c6b9f0fefbdce7a3a72eafe590b65c821cb42c9a7e92419977e70c89"}, key_hash: "sha256:2c995ec853b974072c903e5e75a3ea5772634b15eaef43224c4e4f4a60eff2be", last_seen: "2026-12-09"}

	"sha256:2cabed1940479a76d00acb1f75427fba2d46dd132f56b64dc22b5cb10da00233": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d1d549259edcb15f4d4b360f6b0ee791e9dc284bdc6c7fd8d3af50ae9f019c2", epstein_exposed: "sha256:1b87575a789fa78635955ddece775bd444a9cff4f19ae0ef2d268386ab50a0bb"}, key_hash: "sha256:2cabed1940479a76d00acb1f75427fba2d46dd132f56b64dc22b5cb10da00233", last_seen: "2026-12-09"}

	"sha256:2ced60dc9f317bf7ed87441d96f461136adb7a385f494e3db0ba7e3735610c77": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aca6f85dc39f47574a91715f25b13372985e960ac008c821b5c624b2eca87fce", epstein_exposed: "sha256:2760eb17bb9e4b5abc2f0e4317d13c00ce800a47d82b3718eec4be3ea57201d1"}, key_hash: "sha256:2ced60dc9f317bf7ed87441d96f461136adb7a385f494e3db0ba7e3735610c77", last_seen: "2026-12-09"}

	"sha256:2cf251a6a6115f4fdf49288fa4967e5314687f0278e7d74bf8552ab569ce7082": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c9ae333608c89b317f4c4331a5d0717091f5a50938b8182ad3e99aa9812f8cb4"}, key_hash: "sha256:2cf251a6a6115f4fdf49288fa4967e5314687f0278e7d74bf8552ab569ce7082", last_seen: "2026-12-09"}

	"sha256:2d20597273b185802a91baf698a8b626ab767258010737c5afdb94cdb44e2a4c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1d40b6d4705000bf3bfd84d55c0969f129b568229925dc9b5f3d45d2e96da63", epstein_exposed: "sha256:69a2b99ed4481e850a34c639321c1f23d3254d0275839cb75e365a6877114bcb"}, key_hash: "sha256:2d20597273b185802a91baf698a8b626ab767258010737c5afdb94cdb44e2a4c", last_seen: "2026-12-09"}

	"sha256:2d2a2b3b564f295cc97fe167b3cc632e30d65e239534215032ded9ced76d4822": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:45dcd967dcd2dfd599b9db9e3498f056b8f904538ce613153b09d1c08df6e84b"}, key_hash: "sha256:2d2a2b3b564f295cc97fe167b3cc632e30d65e239534215032ded9ced76d4822", last_seen: "2026-12-10"}

	"sha256:2d325767580d51c02891b49bf63f8a2a07cce96e88d6ed90afb2d729109d205e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ccbb8325e4aeddbdcbd796ef31a06cccda5dc8c8c57780e11d4396f856dbe2bd", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:eb596b845bf17faee3c754670d336d77a97bf384d6c5b24f7e42bfff83d75d6c"}, key_hash: "sha256:2d325767580d51c02891b49bf63f8a2a07cce96e88d6ed90afb2d729109d205e", last_seen: "2026-12-09"}

	"sha256:2d4a9f70719d625fbf764a4c67f8603b43269e8d7b09ca93d7fbcb9f91fe3cff": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:8ec64fcb652e5640e695a97f400d34854b4f58b6320baef2634661f34acae60a"}, key_hash: "sha256:2d4a9f70719d625fbf764a4c67f8603b43269e8d7b09ca93d7fbcb9f91fe3cff", last_seen: "2026-12-09"}

	"sha256:2d61c0e033d170f0cde5d3fc0ba5bd98d28aabbd0a2428e1fc8f284727c8f389": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:225cdc66cde665182386e09e4c930fc20f805a6cbfb55054fbb8542185fa387e", epstein_exposed: "sha256:8c2fa90b07249e47397479d06b43bac91d8f2b9bb0162ee33682770b3ed930b0"}, key_hash: "sha256:2d61c0e033d170f0cde5d3fc0ba5bd98d28aabbd0a2428e1fc8f284727c8f389", last_seen: "2026-12-09"}

	"sha256:2d866dfc2bdb04ef884a4008826e4a49dbd5c6ae7f890e8f90ab1223ea166ea5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bbd489f58073bc52be5c83d6be31813af2f5023fc90a2c070ee15ed20c4577a8", epstein_exposed: "sha256:81341f273cbcec603481cecee9d4482b827c89ee412a9dcdd00c8dfa0418364e"}, key_hash: "sha256:2d866dfc2bdb04ef884a4008826e4a49dbd5c6ae7f890e8f90ab1223ea166ea5", last_seen: "2026-12-09"}

	"sha256:2defbcc0c9db79551de4c8edf6953522ab2dc3cc79990cf99223eb5adac50324": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:cd8d3ca9b5b59f5158435f96f8a859ec07b7ac06098906131e3b8be9026974e7", epstein_exposed: "sha256:b0a195d3721a041774c49e05ae29b86f1a43f91903e14ed5641aac5f42741c6f"}, key_hash: "sha256:2defbcc0c9db79551de4c8edf6953522ab2dc3cc79990cf99223eb5adac50324", last_seen: "2026-12-09"}

	"sha256:2e05fec74d00b47970e96c087d401e1abbe844606444b8906719a1b79aaaab8a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", "doc:house_oversight": "sha256:14dbf162be46c8644538c5daa455c0268fc0651b96ada0dcf262477571d9b00f", epstein_exposed: "sha256:7ad1d0374231687dbe799cc99887488660567b81d61ba157256d2fb09683d410"}, key_hash: "sha256:2e05fec74d00b47970e96c087d401e1abbe844606444b8906719a1b79aaaab8a", last_seen: "2026-12-09"}

	"sha256:2e44115b0b636b58fa0774e1b6815d4f98cbac7d972d71112df597bd48047c2b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8f298cbd0c9c5e7b918ce19adee72d3716be6cd9dfdc433206e72846d1f3ee4f"}, key_hash: "sha256:2e44115b0b636b58fa0774e1b6815d4f98cbac7d972d71112df597bd48047c2b", last_seen: "2026-12-09"}

	"sha256:2e4cc13697a9aae8cdfeab6e44761fabd19c1c44773094fed55548675e5f9c0c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:77908ff05ac4a220a04f008827816005483e79f0476b90a3e5d5d9a5aadcbb77", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:2046d9d64671c1bca00b406fe6d11e9ae48d16fdb93ab698dbafd8d73ba0157c"}, key_hash: "sha256:2e4cc13697a9aae8cdfeab6e44761fabd19c1c44773094fed55548675e5f9c0c", last_seen: "2026-12-09"}

	"sha256:2e6aad958d994fedd337548167b164cc0c6c4f5da8e33802fb97d29f4ff70c84": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d5f39e0d81cf1e023c751f9681e448a9a8ce0c8c6d229ccd86857b0544bc121c", epstein_exposed: "sha256:4e101be886725859ca4f902a2f61539acb9129546e5213d7ffc0cefdc48a721b"}, key_hash: "sha256:2e6aad958d994fedd337548167b164cc0c6c4f5da8e33802fb97d29f4ff70c84", last_seen: "2026-12-09"}

	"sha256:2e73398e94f94b4a8dbca8ec4408f4562452b05b604086824d48d421b74aefba": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b9745c008cffc43a821a11c991b535625c59b0ab3681cffda492069a1effcbf7", "doc:house_oversight": "sha256:4ec8127a82464c3b135b70336628b746c7204bf6c1caee184955681ad442cb84", epstein_exposed: "sha256:4586f869c5ebf65b34bec8e5df3e804dd00d0d3aba057ef3ec5445c8bf706c65"}, key_hash: "sha256:2e73398e94f94b4a8dbca8ec4408f4562452b05b604086824d48d421b74aefba", last_seen: "2026-12-09"}

	"sha256:2f0814f84544770c23f1dc99c67a70fbdac72aa680b818dc16ff7c63c5cb160f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:055be0008b5f09ef84d05bbdf822318f150175897457d2e32bf5e48aeeb55622", epstein_exposed: "sha256:b1ead7baf8e3b3f168458b5c3e5e9117f629c31310d98fb5c59708ecac42ea90"}, key_hash: "sha256:2f0814f84544770c23f1dc99c67a70fbdac72aa680b818dc16ff7c63c5cb160f", last_seen: "2026-12-09"}

	"sha256:2f096d2599be57e2ac6e52775b2f09c986cb8f783e2121037e5d1e2cdf55a5cd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a6b1a007e2417ef0fb757489206a2cc7b2021e42c53eea7250ec0a05c8ea5d2"}, key_hash: "sha256:2f096d2599be57e2ac6e52775b2f09c986cb8f783e2121037e5d1e2cdf55a5cd", last_seen: "2026-12-09"}

	"sha256:2f0ef9b8ef8bc2eec1e82579236a018335684cf589c13816808f54f481aadbaa": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7d0966e88096717a6b9fb660f015260ffdbd7f87a8f6afd0794e6b4df63dbb4a", epstein_exposed: "sha256:1627dfd3c55dea93fb8c38054c52d04079933ae0fe879f0052e43cf7755a055c"}, key_hash: "sha256:2f0ef9b8ef8bc2eec1e82579236a018335684cf589c13816808f54f481aadbaa", last_seen: "2026-12-09"}

	"sha256:2f668f8eb435cefa031a9108046b614f411e344d5c7c69004ec7021cc4d69cb5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:615ba95fa4319ce18753011a3bca7b504151d4143f1d6531ff6ac404ef878245", epstein_exposed: "sha256:a5a40684e3d2d580998ddebb4789a9082db0f8585aa17e4d431df8c183f30a7b"}, key_hash: "sha256:2f668f8eb435cefa031a9108046b614f411e344d5c7c69004ec7021cc4d69cb5", last_seen: "2026-12-09"}

	"sha256:2f8293b085698e761fcc493588cc52b3fad6150f2f6eb16b5d711815ec409cbd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:55af015583d6ecafd376fb05f707720e284e6c686303fa354f0fc7d6ad89f8ed", epstein_exposed: "sha256:6f504294c9b890472399b6b070b6e6453666e5872e236ee3e91495bd063f6978"}, key_hash: "sha256:2f8293b085698e761fcc493588cc52b3fad6150f2f6eb16b5d711815ec409cbd", last_seen: "2026-12-09"}

	"sha256:2f8ae8a0a8d65e284066e78d9e47570277225ec2ef68691bb0ec74673199a2bd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5f255f596f71e5b4af749aba71cbecd5aca957cf48974e50e86d0a29184bbec4"}, key_hash: "sha256:2f8ae8a0a8d65e284066e78d9e47570277225ec2ef68691bb0ec74673199a2bd", last_seen: "2026-12-09"}

	"sha256:2f9bbbdddfa8ae47c1c019657cfa2a3ea60e3f4b33ce918aa5d482a3f9c40e1e": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:2f9bbbdddfa8ae47c1c019657cfa2a3ea60e3f4b33ce918aa5d482a3f9c40e1e", last_seen: "2026-12-09"}

	"sha256:2fd4f67018a8abae99001213e1228ad3df49a2841f0c9e4414769528fd0a4181": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:abad499964d2321f8abad633bb404cf9b66ce138f9f0c2d0709e56363f971090"}, key_hash: "sha256:2fd4f67018a8abae99001213e1228ad3df49a2841f0c9e4414769528fd0a4181", last_seen: "2026-12-09"}

	"sha256:2feacd6a4f5348b826f76a6cf53075760da525e5f2c622b10451eba22664571b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1a8e55bebac35d8c6257463a62872c4570d728dd56a9e6bad48b79bfaa13bf03", epstein_exposed: "sha256:0f17033285524af94a3054cf620621f036fbafd6cd3e9172acba7896559037ee"}, key_hash: "sha256:2feacd6a4f5348b826f76a6cf53075760da525e5f2c622b10451eba22664571b", last_seen: "2026-12-09"}

	"sha256:2ffcf39c34f11bb635c0cb068b48a62c29c355c31ee316a2fe5085962529b667": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:abaf469818e4b056843496b2bd777ac19c52b09dcd0ba27e299c88d7dfbec33a", epstein_exposed: "sha256:7fe2d29ed1afcc2700b4817d58a689545bc16711c34942f48a98f51853d69de5"}, key_hash: "sha256:2ffcf39c34f11bb635c0cb068b48a62c29c355c31ee316a2fe5085962529b667", last_seen: "2026-12-09"}

	"sha256:306eb0f8b0c5a3b76a03cfc46a85cef757f2900b278cc7f2beb4b2252db492af": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:43ba0ba3bcffb979c3392ade0aaf3f7fed026546560d94a5304f4aa08d7032f5", epstein_exposed: "sha256:d7683bbae007959289abc6853c84fd550161080b09a2c416f973c9084cb965b7"}, key_hash: "sha256:306eb0f8b0c5a3b76a03cfc46a85cef757f2900b278cc7f2beb4b2252db492af", last_seen: "2026-12-09"}

	"sha256:30f2125b82be3fae85a464c648339b998a43ace7c5723f253b85dfd6e9c63270": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:30f2125b82be3fae85a464c648339b998a43ace7c5723f253b85dfd6e9c63270", last_seen: "2026-12-09"}

	"sha256:3136891faa12dd1042f840d5d7de754ee248f30c928ed10a49dfcff8239cd359": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1d40b6d4705000bf3bfd84d55c0969f129b568229925dc9b5f3d45d2e96da63", epstein_exposed: "sha256:3943c35f3e0591442a997ffe9a9fcfcec2e590774ad70a6e2f9e702e74e4c54d"}, key_hash: "sha256:3136891faa12dd1042f840d5d7de754ee248f30c928ed10a49dfcff8239cd359", last_seen: "2026-12-09"}

	"sha256:313992fb0866b30a57eb189eba4a7b4702f69b19d24a17796e2de2b0ee813683": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b2f738d7d1b119acbba00d4c3476e540f1dc7a0e2412772e4d66d64621535f9a", epstein_exposed: "sha256:3850c8bb9f280f0570bdb3d49877160cc7a56041f3c613f2008f0135f209a307"}, key_hash: "sha256:313992fb0866b30a57eb189eba4a7b4702f69b19d24a17796e2de2b0ee813683", last_seen: "2026-12-09"}

	"sha256:3170195d746a0dfcd3f199cbfff8ef177891d83b144880ae34523cd07aa2935b": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:3170195d746a0dfcd3f199cbfff8ef177891d83b144880ae34523cd07aa2935b", last_seen: "2026-12-09"}

	"sha256:31ba97757fdc9d9d73722fa6a82c4571dacb85d926bd5a0af4736802e8e85d9e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2a869dc784ae73454b0cef1c5be22eaf8823f8a89c33673367da4124bc0d43f3"}, key_hash: "sha256:31ba97757fdc9d9d73722fa6a82c4571dacb85d926bd5a0af4736802e8e85d9e", last_seen: "2026-12-09"}

	"sha256:31cd8c694251846c334748fef2b475f326165016cfa6d54460f1da37a2cde137": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:31cd8c694251846c334748fef2b475f326165016cfa6d54460f1da37a2cde137", last_seen: "2026-12-09"}

	"sha256:3239b952c860bc89c643ac9787b37ab7bdc1f4cd405194c7822f47a8108ba30a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b6476d3fc3d5d96c975d33a858ccad70e39812679f61df9cfc40ef381f338be6", epstein_exposed: "sha256:3f6cdb72829dc994925a828342915ffeb57e5433adf59fa4db7cd796a4a27445"}, key_hash: "sha256:3239b952c860bc89c643ac9787b37ab7bdc1f4cd405194c7822f47a8108ba30a", last_seen: "2026-12-09"}

	"sha256:326934f9e7667380ace4362a25c78a7ef66a7c572c6770075c6e53550f33efa7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b95ece21b3c9372ec6002eb75eebe1d52b1d73a9492c5fb8be249be0f12d1608"}, key_hash: "sha256:326934f9e7667380ace4362a25c78a7ef66a7c572c6770075c6e53550f33efa7", last_seen: "2026-12-09"}

	"sha256:32707acec58f454fe8666c92509e72de1c7426f64cb02fcdb337a6a0f3712068": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:82901f26b883aade9cf52cd880bce8ef79218e94c248f58338617cf2706a9d75", "doc:house_oversight": "sha256:10a6d6594fa95f6a8fb54507cd47431e2fdc877a98e7d7a438b53a5fb55a1d85", epstein_exposed: "sha256:8bd0f430d2711ae48f8234862c6d1a39a64fdfccfa64e0c4156a854f46439544"}, key_hash: "sha256:32707acec58f454fe8666c92509e72de1c7426f64cb02fcdb337a6a0f3712068", last_seen: "2026-12-09"}

	"sha256:327fc40a63924cdcb5160abc929a5fa48077255319863257d546b94cc58bbae9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d90031bdc36c2453ff7f465854ee1a54c745cce703f1247a1df4a321c0091a2", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8"}, key_hash: "sha256:327fc40a63924cdcb5160abc929a5fa48077255319863257d546b94cc58bbae9", last_seen: "2026-12-09"}

	"sha256:32ddddc0e6b74fd2ff03a62311a81240f69143cd758e998cd9862a3a2142c2bd": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:32ddddc0e6b74fd2ff03a62311a81240f69143cd758e998cd9862a3a2142c2bd", last_seen: "2026-12-09"}

	"sha256:33a03c151d8cfd3edc7c349bf3d5bac447b18386d8975fbfe28a594403ce473a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:40f5d8f1dd67b5d0626d428ab15927647aa4baacc3909e3c582f1be9580d6efe"}, key_hash: "sha256:33a03c151d8cfd3edc7c349bf3d5bac447b18386d8975fbfe28a594403ce473a", last_seen: "2026-12-09"}

	"sha256:33a5f5ee7b60f6cb85d1d023e4064fb2f8b37bc14241fee47aa982449adb11e1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3200787133a755afd76f67f716e426b96ded674f43c89ac0bf11f6e2e339fe55", "doc:house_oversight": "sha256:4ec8127a82464c3b135b70336628b746c7204bf6c1caee184955681ad442cb84", epstein_exposed: "sha256:f5bda15e286bcb3d285f9984dc2297a346e745669991977f4b4ca778ae1ab684"}, key_hash: "sha256:33a5f5ee7b60f6cb85d1d023e4064fb2f8b37bc14241fee47aa982449adb11e1", last_seen: "2026-12-09"}

	"sha256:33a8060eac31bb247362530e96653248d4f7784c2bf32194d2beb362c03c5944": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:06a0ceb6ed50fb010dc2cda69da9af0749ea73a208c03ec0911fa25cc83cb933", epstein_exposed: "sha256:320671f582458c4c6c0b3e960d7b0f7afd68a1acbf68594dbccb47d50cb7510b"}, key_hash: "sha256:33a8060eac31bb247362530e96653248d4f7784c2bf32194d2beb362c03c5944", last_seen: "2026-12-09"}

	"sha256:33e5466baf2e21ac1cc86e7189b76682e9bb9b71bde9b0fba413d48275fbe005": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c48d45033caa6aeeb8a45c1edb1413aca9381cb2a261cffafcda9f0a5212dae5", epstein_exposed: "sha256:a7e38b03d923bd01d2a734efd11b8f8c21914065490fdd3a841438eb34c980e8"}, key_hash: "sha256:33e5466baf2e21ac1cc86e7189b76682e9bb9b71bde9b0fba413d48275fbe005", last_seen: "2026-12-09"}

	"sha256:33eb08a9ede5c300fe6924782ee9a2d353c1c7bdb76bb3ddbe914440c47692f1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:48196398c986f6b06d565f3712b36224dd29aeb39d45725b78902d5c91bcf1e2", epstein_exposed: "sha256:fa655db824402af766a6b529c62fa91bcf7e4d8d21257774351c4be8d86bc2d2"}, key_hash: "sha256:33eb08a9ede5c300fe6924782ee9a2d353c1c7bdb76bb3ddbe914440c47692f1", last_seen: "2026-12-09"}

	"sha256:34196b0cbc713da3e291bb4e78f4f35073e381b97cab844de0b1cf6e21915b1a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:d8b371777b51950d643332e0c843885021f9a356f7caa35fda26132c2c9cfe84"}, key_hash: "sha256:34196b0cbc713da3e291bb4e78f4f35073e381b97cab844de0b1cf6e21915b1a", last_seen: "2026-12-09"}

	"sha256:343d8d9bcc20bb9e2e58de7110bf9d3499bfb4eedcab49c3ee99d88220dca4bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:252bb5e848e1361754d47833fb4a5f8dea172299e340ef1539837f41a6068997", epstein_exposed: "sha256:dd26f64523203e79f169e1486bde530fc178670596ebb27084438d22df9fb5a9"}, key_hash: "sha256:343d8d9bcc20bb9e2e58de7110bf9d3499bfb4eedcab49c3ee99d88220dca4bf", last_seen: "2026-12-09"}

	"sha256:346970b736a96317a39f51ed1814ff1f12ec60b74f8b057f95f21fef25cbde66": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2b111a9d374f02c108f276072cbee5309c08ba69bf2e0d26518df94a718edc4b"}, key_hash: "sha256:346970b736a96317a39f51ed1814ff1f12ec60b74f8b057f95f21fef25cbde66", last_seen: "2026-12-09"}

	"sha256:346a5c4106fa0af47d88ace5e25680da138e8cd05efb36ac3ecb2ac0ceb3b68c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:083b3352a3391ba52fe49b8c9f72695fd76dc61bd2efb1b05df291b75eacd832"}, key_hash: "sha256:346a5c4106fa0af47d88ace5e25680da138e8cd05efb36ac3ecb2ac0ceb3b68c", last_seen: "2026-12-09"}

	"sha256:3570bd8e4cde5983adb5ac21cccc450998f1d7b9fd49b8d44a22bd6e0428f35e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d4714f6b23d5aaa81ddf4528f6d08204641f2d6e4bad1d94e6df54a33b7727a0", epstein_exposed: "sha256:6c632149748ad5a4224d0cd31036340e7d0485253a69abea88038d0f382ea110"}, key_hash: "sha256:3570bd8e4cde5983adb5ac21cccc450998f1d7b9fd49b8d44a22bd6e0428f35e", last_seen: "2026-12-09"}

	"sha256:35fc99d81cfd6f9bdd9f86db7f11ec92b2aeaf98c721ad7bcc053249a9979ff4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:400e459fba6e1ddda45acf8389c7dc3fc9ce01a66890c612170e028ba8c3f562", epstein_exposed: "sha256:3d31ed163ab5189f5a5e19a58d9e99a8f080407e427652eeaaaaa8261712126e"}, key_hash: "sha256:35fc99d81cfd6f9bdd9f86db7f11ec92b2aeaf98c721ad7bcc053249a9979ff4", last_seen: "2026-12-09"}

	"sha256:35fdc7e435ecf6a40e0749f90847249192855eb147f73b5faa7c5a277dc1f85f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:95c9c1424cc79f0c0ae298fa24f89948ca54fdbc1cb62b7fcbbc5907b79c8cdc", epstein_exposed: "sha256:ffd5bfea585ea4e3f2d925ff53f71b74a3a88d6643d98e6dd042d1ddc8be79c2"}, key_hash: "sha256:35fdc7e435ecf6a40e0749f90847249192855eb147f73b5faa7c5a277dc1f85f", last_seen: "2026-12-09"}

	"sha256:363b56498fc35df758ae964a576fd9e81391592faedd0815760ab72f183f8ea4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:163679aeafedc22dd091af79d524a8a962cd107cc1258f75c5f9ef6dd8024547", epstein_exposed: "sha256:74a3290c3835e0dd6f8134a17dc3ef7cc126c407cabf9846d8dc10777e830ecb"}, key_hash: "sha256:363b56498fc35df758ae964a576fd9e81391592faedd0815760ab72f183f8ea4", last_seen: "2026-12-09"}

	"sha256:368b12cb3b3086df92abf5dd92c71d07062dc8f6db05ad2a04b57b8a11f143f1": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:00f291e15377c7794d8c5658772a5f9ad52dcb67bf7f70073e672c61346d4bb4"}, key_hash: "sha256:368b12cb3b3086df92abf5dd92c71d07062dc8f6db05ad2a04b57b8a11f143f1", last_seen: "2026-12-09"}

	"sha256:36965290bf86c05e899072bb7051a887e8f3b2578db27db1bdf2eab5fe9ea27e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6decc31b86a333ee57d12049653015f83b4ccf6b26307d3add034cf7a420ea0e", epstein_exposed: "sha256:837ca949a5bd693c2c496802c223bebc013f9b805ba7df62b7a50fbe2dd4a487"}, key_hash: "sha256:36965290bf86c05e899072bb7051a887e8f3b2578db27db1bdf2eab5fe9ea27e", last_seen: "2026-12-09"}

	"sha256:36b7fc5adb913b5af4240bf96569ba0710b1f29445849dc4b37cc500dbe21223": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:f5dd81609715e0f4b8d3709b1bf5cdff29af8993df0fe9e9136420eceba96d72"}, key_hash: "sha256:36b7fc5adb913b5af4240bf96569ba0710b1f29445849dc4b37cc500dbe21223", last_seen: "2026-12-09"}

	"sha256:3716e17a3e545b6b47a72d3ba5db6a53120ae1ab34d49ec002ea027513629d4b": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:3716e17a3e545b6b47a72d3ba5db6a53120ae1ab34d49ec002ea027513629d4b", last_seen: "2026-12-09"}

	"sha256:3717fbb989ac4d5ba483fdee8b466814cd5b65c314fc2e8bbba78dc464c22d82": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:56f90bd42684873414b31c42ba026a6c739daa63584404a401f6c9098cb295f9", "doc:house_oversight": "sha256:73d748da8a0ae3079acd337d65877c765d8f953a40344f1dbae763248bb86641", epstein_exposed: "sha256:c6eca9fd70082d99b6a63ceb7c13dedddf78e586f15dc47a5270526dc6d1d954"}, key_hash: "sha256:3717fbb989ac4d5ba483fdee8b466814cd5b65c314fc2e8bbba78dc464c22d82", last_seen: "2026-12-09"}

	"sha256:371c9cb78a67a3e559ea990fffae50874d3a1f7498c049ed45de69bbe6b0a23b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:93da1fda7d5520a2cb0cc7bd4c5b82491a972abfe269c357dfa77525f6718168", epstein_exposed: "sha256:00b763aab08aa099bdda28cd48513b50a3984dda54b59bef0add7fbbe3316bfa"}, key_hash: "sha256:371c9cb78a67a3e559ea990fffae50874d3a1f7498c049ed45de69bbe6b0a23b", last_seen: "2026-12-09"}

	"sha256:374425e8b31cb6764249bb1c55cc52b41032bc27fe992f8191139f4bc50878e0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", "doc:house_oversight": "sha256:10a6d6594fa95f6a8fb54507cd47431e2fdc877a98e7d7a438b53a5fb55a1d85", epstein_exposed: "sha256:c43234819f35b58e3493f97059fe435177e6edc0bc2753c545f739aac73675d5"}, key_hash: "sha256:374425e8b31cb6764249bb1c55cc52b41032bc27fe992f8191139f4bc50878e0", last_seen: "2026-12-09"}

	"sha256:374c9d889a88f98767215814bb4b0a5d382ee63212121ccd96076f372c859384": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:374c9d889a88f98767215814bb4b0a5d382ee63212121ccd96076f372c859384", last_seen: "2026-12-09"}

	"sha256:378d6f4766a74e8d763c0b27cf473c7145c5a9f4616e3b0b5194fcdc0ef97012": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9b1cacdc45cbfd5fd08f86afbc0e4063e813624a7718b2c7c62a6fb1647e4a1d"}, key_hash: "sha256:378d6f4766a74e8d763c0b27cf473c7145c5a9f4616e3b0b5194fcdc0ef97012", last_seen: "2026-12-09"}

	"sha256:384546dd087f0ec72b32b0d9e4b19d67396c7521eed98b6b37b3e6d0229c5177": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:ff66bcac03e15f01ce352da0147206552aa9baac0d56e13595b41e0b2e7df703"}, key_hash: "sha256:384546dd087f0ec72b32b0d9e4b19d67396c7521eed98b6b37b3e6d0229c5177", last_seen: "2026-12-09"}

	"sha256:385e90fc8cbab355ef00247b5fd4ee164ea3af070dc1006d58bef06ed1a1879b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:96cac169a63c2e6026f6b910cb3f1680cb12b47be6fa9df9bfa0d29ea558f829"}, key_hash: "sha256:385e90fc8cbab355ef00247b5fd4ee164ea3af070dc1006d58bef06ed1a1879b", last_seen: "2026-12-09"}

	"sha256:38656955268e6d4bda705342d00198470404b125b91299f72b560153a1911d3b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a6711507bd007aa9485a3fd937e7eb1a88a94b6018220bb57aef8d62385cba54", epstein_exposed: "sha256:eeea49066224a6c22fd1424334e63a48c24cf392a211acce7e64e9f72e6c3b1c"}, key_hash: "sha256:38656955268e6d4bda705342d00198470404b125b91299f72b560153a1911d3b", last_seen: "2026-12-09"}

	"sha256:3889d65805a0b367244babdd69940c741c5762177b312c9806b113268b9eeea5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:30228785343c063781aea414ad6485362af2adc165a04dffbd5720613810fa99", epstein_exposed: "sha256:a7b780d899fef18a8ddc6d8012843b6cc60396c71bb9fc7dc453d508f69e12ba"}, key_hash: "sha256:3889d65805a0b367244babdd69940c741c5762177b312c9806b113268b9eeea5", last_seen: "2026-12-09"}

	"sha256:38b78614a08177821af583b691c43288316b55c24615127ffd61c80e30fbc7fd": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:38b78614a08177821af583b691c43288316b55c24615127ffd61c80e30fbc7fd", last_seen: "2026-12-09"}

	"sha256:38c09306fd8c8ada286b8de1f06c0cf26813463525d9fadee6ced81a0d212e3b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b75277143ce93b11d1160e113dbb81001aee657daf6230f26959a012205fd45c"}, key_hash: "sha256:38c09306fd8c8ada286b8de1f06c0cf26813463525d9fadee6ced81a0d212e3b", last_seen: "2026-12-09"}

	"sha256:38e4f88ab5ec44a0227903ac44daa8888c8b5b1c311180633f5fb89a1abcd4df": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9a89e53086b4a7a2afe5ab91f1ae61ca63da7a81bc41125e561b909fdc982d65", epstein_exposed: "sha256:8ef920feae76aff7356032064b4cda450d3fd964841b5d77c8e7ec25cb0da099"}, key_hash: "sha256:38e4f88ab5ec44a0227903ac44daa8888c8b5b1c311180633f5fb89a1abcd4df", last_seen: "2026-12-09"}

	"sha256:38ec0b0e71c9c969612ab3c18f5e9756d2b389d6bf5ef3c4e5a3767f2ebc7ef4": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4a6fa6ea6a7068510d35ab926968397ab1a7a2bed677e1b1f08565fe5df09459"}, key_hash: "sha256:38ec0b0e71c9c969612ab3c18f5e9756d2b389d6bf5ef3c4e5a3767f2ebc7ef4", last_seen: "2026-12-09"}

	"sha256:38f7687f64e9d997c14eea570325e1a068fb24aadd6229e0ef1982798412a1ef": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:71b4b387046dd1916d7165f52c211c9231a8db1c9231abb5d837a1e95f1c4454", epstein_exposed: "sha256:33ad3e77c5918ae07fe3cca1409dd6018c07c1966c44349da43eed6d1c3bc9f6"}, key_hash: "sha256:38f7687f64e9d997c14eea570325e1a068fb24aadd6229e0ef1982798412a1ef", last_seen: "2026-12-09"}

	"sha256:390d77bacea3a9522771624d85550f26a9f5bfd8cf9719c356207b64cb5f6665": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:390d77bacea3a9522771624d85550f26a9f5bfd8cf9719c356207b64cb5f6665", last_seen: "2026-12-09"}

	"sha256:3912cfab6385d14857c7bf0c7f5248825f7cc02af1a4613df2c4b22a0fdd8353": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:46452b26e9170a57bef72890ecf372708b79cc4cdf4bff988db8776c92a3e01a"}, key_hash: "sha256:3912cfab6385d14857c7bf0c7f5248825f7cc02af1a4613df2c4b22a0fdd8353", last_seen: "2026-12-09"}

	"sha256:3913a752d3031a28fc990819986e0742424b6815f8c3a6e4ba948803165bda8e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:65d162a831131ee2bed45cb88b08a8454c050d179f5d611b9319c64a27d6360d"}, key_hash: "sha256:3913a752d3031a28fc990819986e0742424b6815f8c3a6e4ba948803165bda8e", last_seen: "2026-12-09"}

	"sha256:391ab5cbedbc4630c1be8f1b08ae5b7bb655e60967bf5f099c9fd8b0b5b327f0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:14433bb4140de615f47584b5fa4df07e8cdd93d090f2496f58f2c1a06fad2efd", epstein_exposed: "sha256:351cb0f39815801bff9460145224f7150e7f65e8c8fbef52915387de3ea79756"}, key_hash: "sha256:391ab5cbedbc4630c1be8f1b08ae5b7bb655e60967bf5f099c9fd8b0b5b327f0", last_seen: "2026-12-09"}

	"sha256:391c4a622247de68d397c44b545285d859d22e9b3b2e2547d209c46b5cf55116": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:118dfdb55ec15073e3a0b3bc2564556df75039fffa3bd7783007be24fefef177", epstein_exposed: "sha256:321946fa0ae245b4429079be8a280caab17d3c132df238e4118f172b645d5808"}, key_hash: "sha256:391c4a622247de68d397c44b545285d859d22e9b3b2e2547d209c46b5cf55116", last_seen: "2026-12-09"}

	"sha256:392611d1bfa5eed21d63d5f16a65924336afa58865d5ea80acb05e67b8bdcff0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f8e28ffd911aba3327c55490c9e1088a73db920b3dce6b0997b83f057f24435c", epstein_exposed: "sha256:200db61d72ca71b92de322793a6970bd7d8ae16ccc91aba47d1e1dc5b9f1d5b4"}, key_hash: "sha256:392611d1bfa5eed21d63d5f16a65924336afa58865d5ea80acb05e67b8bdcff0", last_seen: "2026-12-09"}

	"sha256:394dabf9bf625c2674c4bf4fcdf5fd9e3b9cfdd9fdc7a0783ba2f95d4dcbfec8": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:fc159ef4170e79cabf4594cfeff5156fd0a65b0b65661b92952ef14d9c3f3f5b"}, key_hash: "sha256:394dabf9bf625c2674c4bf4fcdf5fd9e3b9cfdd9fdc7a0783ba2f95d4dcbfec8", last_seen: "2026-12-09"}

	"sha256:39623cce163832f3e9c51b6d624c7f6af3defe44baf69a8686024dce90ccb9df": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d819ca9aea9ee9244e957afe3bcc6fd0dacd99dbf2dfbae61400d388d36f81da", epstein_exposed: "sha256:e7acd09eac62b2d76f33183b70b9fd01ebe411bae36a7f9ca2f44ba2b27136da"}, key_hash: "sha256:39623cce163832f3e9c51b6d624c7f6af3defe44baf69a8686024dce90ccb9df", last_seen: "2026-12-09"}

	"sha256:39718c62c4320f962e4bb00baf1351e36c1c8f7fdd4e47ae5d3aa8d2b3741f87": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e1b93aa4c0e28402fd2f83442cd339bfe1ef3b52ddb4115ee35760a15804f24e", epstein_exposed: "sha256:22cdd72ef97ffb6d57ed69d3ce9caca6a842ad64416083fea0a7dea389a8c4e3"}, key_hash: "sha256:39718c62c4320f962e4bb00baf1351e36c1c8f7fdd4e47ae5d3aa8d2b3741f87", last_seen: "2026-12-09"}

	"sha256:39a68a74df604ee4b53a87a0ff3353880cad37c60d79c2aac3d176811b8d6b2a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2edaf48a5becf97293f0c00493f0e5ffc4730769a28858febc92d3a3078e4626", epstein_exposed: "sha256:d653113c7da3894adbd2050f8bf2c9205135d6747806f663abc559d7f8c50904"}, key_hash: "sha256:39a68a74df604ee4b53a87a0ff3353880cad37c60d79c2aac3d176811b8d6b2a", last_seen: "2026-12-09"}

	"sha256:39cd35c194cdda74b13880b7931c25b859daf84826c1d0daa570fba4359af7e8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:58973cc12d108091eaaea657079c2411a00d6e6a8d412b8f75f09660ad62ffa4", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:51c30fc69ce3c5410af778e45466fa7e927ce73f8343f5dcff1521d907256c46"}, key_hash: "sha256:39cd35c194cdda74b13880b7931c25b859daf84826c1d0daa570fba4359af7e8", last_seen: "2026-12-09"}

	"sha256:3a3baa37c9d9e6a9f3c002ca2d1efef0485af4242e7b10122c0d731f1142c625": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:cacf75d541392cb4eb34a504f4b124b2a92cd266e702cb049c7db0991c28f5a5"}, key_hash: "sha256:3a3baa37c9d9e6a9f3c002ca2d1efef0485af4242e7b10122c0d731f1142c625", last_seen: "2026-12-09"}

	"sha256:3a41b7fbfdd83662af5dbe95e585646619dcd551d3baa5362846e92bba4dc5cc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4fc38ac0877002875255c46679efc44c8d384f647f44878f29bd9671575614d4", epstein_exposed: "sha256:4605f3b2a04a5093a64dcd7f6788bd565226d0da444ad2bbfa7e7f5e94441f16"}, key_hash: "sha256:3a41b7fbfdd83662af5dbe95e585646619dcd551d3baa5362846e92bba4dc5cc", last_seen: "2026-12-09"}

	"sha256:3a478198ce100d2a87cf23741e6f21e4091d1b25f0112c62c9da139e86a42ae2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ffcdce9601a5eb54a3b303913071f7676e77e9c4d657224cb2a64bcf05194367", epstein_exposed: "sha256:ca345ad5bd14b1a8d89000c28dfae643a23e05c583008a28257e801ac204e842"}, key_hash: "sha256:3a478198ce100d2a87cf23741e6f21e4091d1b25f0112c62c9da139e86a42ae2", last_seen: "2026-12-09"}

	"sha256:3a47e519c5d4a5d3d926dc2069ec91a447d43172d4d2256da0c71bdb6d29c35d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:083bb6811cdae3891b7d034a1f49879f9b5ad75db7e854aeb41dc39930047375", epstein_exposed: "sha256:f2e9ae2c18fa0d7a25f7274d3b0c8d929d49ad457a96c55c608c9b83e8d0c3df"}, key_hash: "sha256:3a47e519c5d4a5d3d926dc2069ec91a447d43172d4d2256da0c71bdb6d29c35d", last_seen: "2026-12-09"}

	"sha256:3a74bb2f153c9ec322988b7744d8ba67890fc9687baeec41b7119ad944515182": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:89c430f74f465f5fc0c65dc26f40022b2e33cc2b0bf8b64c7ec83fc850ff1a43"}, key_hash: "sha256:3a74bb2f153c9ec322988b7744d8ba67890fc9687baeec41b7119ad944515182", last_seen: "2026-12-09"}

	"sha256:3a898674f5ae068d244edc02d286014845a21d48877f66609fd3de003c630ae4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4028ae12576ed6d17c8fd53a0039c1e75d864518a4515b97368fc452ec24492d", epstein_exposed: "sha256:385d88369adb23aff2017f58f07741d6ba6f019c7f3829ea6e056ec98edf35d9"}, key_hash: "sha256:3a898674f5ae068d244edc02d286014845a21d48877f66609fd3de003c630ae4", last_seen: "2026-12-09"}

	"sha256:3abda97c0602c5bb75adb4ab168d96235bce9a87e8dcb50ba7e8e45eae2997ad": {status: "excluded", reason: "ticket 51 human review 2026-12-10: only appearance is a contact or phone list (ADR-004 excluded class)", excluded_class: "contact_list_only", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:89f9ae33daff94c965aee3dda22a590abe8c0fdf03cc7fe45c9ef040f3c2f062", duggan_usa: "sha256:705421b2893358800dd57fe3c9de34526310925ad6eedcaf9bcaeca930e369b7", epstein_exposed: "sha256:cd300f05a837c32ab93359e01530f4578f7ec9abcc23cb1a5c4ba19060cf8b2d"}, key_hash: "sha256:3abda97c0602c5bb75adb4ab168d96235bce9a87e8dcb50ba7e8e45eae2997ad", last_seen: "2026-12-09"}

	"sha256:3ac8d4d305c875199c1ee7d39e2703e77d47adf520026db9b39f68474f4dad60": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1d40b6d4705000bf3bfd84d55c0969f129b568229925dc9b5f3d45d2e96da63", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:89df70eb7bf705125c5adff4433c6cf9ba99d72f8b64e0aa40c86a3c9bfb51c7"}, key_hash: "sha256:3ac8d4d305c875199c1ee7d39e2703e77d47adf520026db9b39f68474f4dad60", last_seen: "2026-12-09"}

	"sha256:3b23ddaafb411e948ddd62f86fc661c6768621961f530d8de8b86526dcc4a053": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5e607fdf5287e34fe17d7fb7fd0aace44db640fa6f8fd8a621bc80860391ce13", epstein_exposed: "sha256:f42a23b70f636fd4603cb13aa3537dbc4ac1cfe9a799f9ec6289b512c03a9f3e"}, key_hash: "sha256:3b23ddaafb411e948ddd62f86fc661c6768621961f530d8de8b86526dcc4a053", last_seen: "2026-12-09"}

	"sha256:3b2b9e2184d95369345b8f78a20a248d049cf523eeeb4168fe15d986da952f8f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:59d2126c0a9ab06845a4c135c53bf45ccf73e7cf8d81f2086888eafda9962152"}, key_hash: "sha256:3b2b9e2184d95369345b8f78a20a248d049cf523eeeb4168fe15d986da952f8f", last_seen: "2026-12-09"}

	"sha256:3b609c74eb54ce92bfa29c903bef7b3862e89b6eacefa0bc9dcd4647f0646195": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d8e8844e9bf0c2df33bed4921cdd34bec6b35ebc19bd06853daccc49dbfb337a", epstein_exposed: "sha256:104037ccf70fcb5dc067ce28f3b87bdd0c0a5e1b88e47b87195d1c6de5c7a44e"}, key_hash: "sha256:3b609c74eb54ce92bfa29c903bef7b3862e89b6eacefa0bc9dcd4647f0646195", last_seen: "2026-12-09"}

	"sha256:3b91a300685bdebe8b56fc033d5fd52f8a586ecff2d67af86fad2f0b0230201e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d5092b82cc63d36c103d18c93f5156ec61054824a0535399e9917173fc2ca2f9"}, key_hash: "sha256:3b91a300685bdebe8b56fc033d5fd52f8a586ecff2d67af86fad2f0b0230201e", last_seen: "2026-12-09"}

	"sha256:3b9e7d942aadce4922e8d6d65130c9beb835a5bf62df0b7a1d31dcfa2c09c42e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:548ad344b0a818ca31bbc45558d6c25094325ea50181ef99b21eddd654ec7463", epstein_exposed: "sha256:70774ba0026a3a99737fb44e1b38b964b8f3f2dbf10e392e49036d9ae529a2c4"}, key_hash: "sha256:3b9e7d942aadce4922e8d6d65130c9beb835a5bf62df0b7a1d31dcfa2c09c42e", last_seen: "2026-12-09"}

	"sha256:3bcba2fc29091fd901b5b4075aea22101f5063bcb6c7402c85e8bbaa73303b91": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b273f34a4f89d8df8e7a1f8aa600bbdedbbf543286c729c73b780c86078befb3"}, key_hash: "sha256:3bcba2fc29091fd901b5b4075aea22101f5063bcb6c7402c85e8bbaa73303b91", last_seen: "2026-12-09"}

	"sha256:3bdfd0ca7216d1039864af15690f8c8f2a74864b7f73907a451be512bf2ec859": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:af211643c3b40a5efe496a2ca31470b65c35a96f2b0319ee565b8937256eb4b3", epstein_exposed: "sha256:c9af5b338b809f904085cb817a7484b96768f8b146d0a7097ab910dbf3d2804d"}, key_hash: "sha256:3bdfd0ca7216d1039864af15690f8c8f2a74864b7f73907a451be512bf2ec859", last_seen: "2026-12-09"}

	"sha256:3befd5ea333cd05440a709ebf5804cc570ea179eab4044b5e76e05cc2d0da825": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e19455811a549e56ac6c48100bfbb0b8c04667c271a0e9a90854299d26962041", epstein_exposed: "sha256:41022bbd57425190978a3187b881a97f8936b32c9d739a838bcff45091dfdcb1"}, key_hash: "sha256:3befd5ea333cd05440a709ebf5804cc570ea179eab4044b5e76e05cc2d0da825", last_seen: "2026-12-09"}

	"sha256:3c166e312adc91e309c6ab1a28410254708445c968dd1aa0a0886903a16adda5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0e6954340b0425d3b7cb9ee69c37cef8dca5048984ff975e52b5e2aafff4884c", epstein_exposed: "sha256:be4643158c4d63d40892d4b49d12bc2b91d7e9b88dccd5f2e8cfe9c541898dbf"}, key_hash: "sha256:3c166e312adc91e309c6ab1a28410254708445c968dd1aa0a0886903a16adda5", last_seen: "2026-12-09"}

	"sha256:3c18f86d7af27167938412a191bfaf8aef7f82b4a5ce85e62c84f39423c1d6e7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a7b4ed90ebb09973e60b95e0f53dc40ff246c0fd91bae34d279ac104eca53cc7", epstein_exposed: "sha256:0994bbd247670df5a263db431725b59f013d4c972364f43f41b923ebc29fec33"}, key_hash: "sha256:3c18f86d7af27167938412a191bfaf8aef7f82b4a5ce85e62c84f39423c1d6e7", last_seen: "2026-12-09"}

	"sha256:3c1da016407b6a4b53f2b4a4806798453fd47525c2f2c5342ad07bd8aa55e2ee": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ffef9915601574612ed323dfc321250410460c276530473a8456c5401f560bdb"}, key_hash: "sha256:3c1da016407b6a4b53f2b4a4806798453fd47525c2f2c5342ad07bd8aa55e2ee", last_seen: "2026-12-09"}

	"sha256:3c3964a109b9f9e2edbc2fcce5f8a9303e5081c269007457b54fc6340e4967c2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6e69e60736b128de5ad83f763894cf4f01db38141a5a5db3133f4a6798e10b1e", epstein_exposed: "sha256:bafbc38bcfa916790c69e3160fb57f89cefe9ef12f5fe6bc4be16f9105b04203"}, key_hash: "sha256:3c3964a109b9f9e2edbc2fcce5f8a9303e5081c269007457b54fc6340e4967c2", last_seen: "2026-12-09"}

	"sha256:3c8111dc7267ded4d2f29d3b228e13b4fb3a4906af23d37aa6758bcc40968d38": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aa0f96b5046814060d49e15c05a4740d3263cfa3786362acef5b7f0c663c9e0f", epstein_exposed: "sha256:f33d51f0fe5a1c1911752a46b6d1ddbd81287ba7746df0ad011167c174630d4c"}, key_hash: "sha256:3c8111dc7267ded4d2f29d3b228e13b4fb3a4906af23d37aa6758bcc40968d38", last_seen: "2026-12-09"}

	"sha256:3ca0f76657cf387c59c811bb803a848c83fdabaee940e22caed2b62288678f51": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:25b939151b5c7674b6962e87a9f16ba2c736fb48dc7c83f114d9687d42d34e4e"}, key_hash: "sha256:3ca0f76657cf387c59c811bb803a848c83fdabaee940e22caed2b62288678f51", last_seen: "2026-12-09"}

	"sha256:3d2dd390df345805d87228a19a88bfc0dcf9913082e3e88d1bdf84c4f0e4933c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:272ff9de96fc3213565598203c79727a3f5c285af9234c96496aada99d116785", "doc:house_oversight": "sha256:10a6d6594fa95f6a8fb54507cd47431e2fdc877a98e7d7a438b53a5fb55a1d85", epstein_exposed: "sha256:4934ab6f1a83f7a6ff7383b265d04808c30f73f182a8dc084a22e78704f93165"}, key_hash: "sha256:3d2dd390df345805d87228a19a88bfc0dcf9913082e3e88d1bdf84c4f0e4933c", last_seen: "2026-12-09"}

	"sha256:3d33f371b3a4fa1d71555836b8e0c5348184911b4ca442d5c079fe51e6f37bff": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:3d33f371b3a4fa1d71555836b8e0c5348184911b4ca442d5c079fe51e6f37bff", last_seen: "2026-12-09"}

	"sha256:3d34cdce5354b6e8b95eec1f720abeaa07f57f278a295ada27ba0a35bd40035a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:70f035a9e60ecc5a9a4fd95ccdace7650a064a87c6637b43682a4d2aef3b3f35", epstein_exposed: "sha256:7c6985e87a7399dd516221ec9c32780fe3796c075d5ac6261be5d70b0fc45a6f"}, key_hash: "sha256:3d34cdce5354b6e8b95eec1f720abeaa07f57f278a295ada27ba0a35bd40035a", last_seen: "2026-12-09"}

	"sha256:3d931c798d8889fa243757e2561b5a209d4db025b4ef24beb8e675e894c6d723": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f84b190097db7f497d71d0d4b71367d7fa760a61163033f3a43d8c1d1beab53b", epstein_exposed: "sha256:b87b2e2b0644bafc0e56c8354460e9abd98a6ef31f126896db6304aa338079e2"}, key_hash: "sha256:3d931c798d8889fa243757e2561b5a209d4db025b4ef24beb8e675e894c6d723", last_seen: "2026-12-09"}

	"sha256:3dc3d2af98e05d6d81624b37ab4137896540e5dfac5d66d5a2b6a2b09f189e1e": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:3dc3d2af98e05d6d81624b37ab4137896540e5dfac5d66d5a2b6a2b09f189e1e", last_seen: "2026-12-09"}

	"sha256:3e0488755d65e60ee53942d1344bb0c4cd8223f9761d48f7cbd59197012e7733": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:573cf745c2bc1d1c6dcc5eeb0efdf83810996a8b32b4148777e89a3cca4cf69b", epstein_exposed: "sha256:96bde0905933571617a86918507291d6d987a7c4ec5a87b54f029129dc50b81a"}, key_hash: "sha256:3e0488755d65e60ee53942d1344bb0c4cd8223f9761d48f7cbd59197012e7733", last_seen: "2026-12-09"}

	"sha256:3e2d767164792a9645378b5d5b5509300cce1f652193debe3a05c75d64c5477a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5a55274874b4e09d98c0b8075a9558b62619152ea22afca747aece827e3ab3e3"}, key_hash: "sha256:3e2d767164792a9645378b5d5b5509300cce1f652193debe3a05c75d64c5477a", last_seen: "2026-12-09"}

	"sha256:3ec6767464de2a843e570435bec622834f6c3e30d70664c22dcb5f3131329e29": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:4edbe1ab3dcab364304720cbf47ed067d22ad95ad819ed1c42603ff7de9f2103"}, key_hash: "sha256:3ec6767464de2a843e570435bec622834f6c3e30d70664c22dcb5f3131329e29", last_seen: "2026-12-09"}

	"sha256:3eea3265e533dfed782e2901de19cdceacb5b084803f9ca610088b66aecc5742": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9934f03a1357df31e0576cdf72bd5d28451712a683425995d48014a322adc8b2", epstein_exposed: "sha256:ee3a1c2fa7d072a852a04c8a9cde9da9e534f914ccc10404eae40dbfa86256ec"}, key_hash: "sha256:3eea3265e533dfed782e2901de19cdceacb5b084803f9ca610088b66aecc5742", last_seen: "2026-12-09"}

	"sha256:3f1aef678114b7041e6b784b4b9a7cc0c1b8a88154fafd3e08d55061929b29fd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e3e312ddeb056dfb810e46f6ff2d469b79e3a550bc1a623b61bfd6c03af4702c", epstein_exposed: "sha256:a36f9e67abb7cd9479258e2ffb6bb11c390e1a40ffa0f9b7dd09cacc05bf3fa6"}, key_hash: "sha256:3f1aef678114b7041e6b784b4b9a7cc0c1b8a88154fafd3e08d55061929b29fd", last_seen: "2026-12-09"}

	"sha256:3f230862191f557f614272d89af81842fdf6ac213c9f5f5d33576c2d947f19be": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:33664c830af9083a3bdbf65de0e0946df99158a663c703e74e72e579a36ad0e8", epstein_exposed: "sha256:7c1d1f943f4c810f8fde72ebb34973dd241276fdd586983986f038952bc0426c"}, key_hash: "sha256:3f230862191f557f614272d89af81842fdf6ac213c9f5f5d33576c2d947f19be", last_seen: "2026-12-09"}

	"sha256:3f37f7643fb1fcf30a64065fc23dcad00fa4bd8ec48513762c69a02650e227a7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:846f65cb63ef07670afad88c3714d28469858310b79ece0e7c259e4d435539a7"}, key_hash: "sha256:3f37f7643fb1fcf30a64065fc23dcad00fa4bd8ec48513762c69a02650e227a7", last_seen: "2026-12-09"}

	"sha256:3ffd5960d9d27a3798fb66ddc74da01401068c7517463a53adb9f8b43c50aaae": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7235aa9b0bc909b9fb5c83ef6b11fd6b55cce6cdf9811f9fe86ee4b75ceaeeb6", epstein_exposed: "sha256:17a97d7cb988f3b8fdef867eae8e7702e9adf420096d4d235141e4b9bddcb109"}, key_hash: "sha256:3ffd5960d9d27a3798fb66ddc74da01401068c7517463a53adb9f8b43c50aaae", last_seen: "2026-12-09"}

	"sha256:400770d5500a125d5f91044f083e41aaaa1fac39dfe986040fe89aa3d818f5bb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:16f84de41fbd3d4f337a1cd6fdb85bfbdf0e16da4ee31cfb5dc44782b4ee747d", epstein_exposed: "sha256:215ffd2e41f981ef80af6f296eacb8ed544add32c46d60dc8493729d7076fff8"}, key_hash: "sha256:400770d5500a125d5f91044f083e41aaaa1fac39dfe986040fe89aa3d818f5bb", last_seen: "2026-12-09"}

	"sha256:401aa8c3ca515396e97c76a41824d713de297d284d4d4ee9c15193023c84789f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:da1d747521bbe82e8dc42f06eec843b38c7efeefed0d862689d6b978558d3cf8"}, key_hash: "sha256:401aa8c3ca515396e97c76a41824d713de297d284d4d4ee9c15193023c84789f", last_seen: "2026-12-09"}

	"sha256:40624f915951534f156797024ad223c35debc355e606aa7c927aabac79e1b44e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:312680ebeef2cd5ae353713a805d98e6dfd02c63a63ae80427ddd1f056c7fbdb", epstein_exposed: "sha256:7d2679d06f821100b142493eaaa47aa9a649b2304dfa7af5aa92656d3fd7506a"}, key_hash: "sha256:40624f915951534f156797024ad223c35debc355e606aa7c927aabac79e1b44e", last_seen: "2026-12-09"}

	"sha256:40765bf296ac99061de587c51426272f2558ab70428026e7b7ea9924db856c73": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:910f94f8c9cbc75ec68228f341d852b5e530b08238b3db51cd665705da1b1c34"}, key_hash: "sha256:40765bf296ac99061de587c51426272f2558ab70428026e7b7ea9924db856c73", last_seen: "2026-12-09"}

	"sha256:40cbb1f88b10998a47ddf5f2f30956d3534a7f5db008e9408f977a9cb83f752e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3ef17ff6f73f451cf339537e76c51468e0e8a1139aa4658e4971fb5ba217565d", epstein_exposed: "sha256:cc812ae646a8ce3a1831669e82d2e4778d2e699ac57f8048ae3c033436734d0d"}, key_hash: "sha256:40cbb1f88b10998a47ddf5f2f30956d3534a7f5db008e9408f977a9cb83f752e", last_seen: "2026-12-09"}

	"sha256:40f3174c7d9eb26a12fe4b17cc7f8f6a117671cf6d3c901ed513fdb242247752": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:24714b529719dc0e23e2f44127da0aaa03da8c88353cbc835fe52a1fd2194d97", epstein_exposed: "sha256:ea93eded71a54c58f61d0937c040a505fed1335182de7abbd62104e0080450e9"}, key_hash: "sha256:40f3174c7d9eb26a12fe4b17cc7f8f6a117671cf6d3c901ed513fdb242247752", last_seen: "2026-12-09"}

	"sha256:40f674b968ea322e757284964b7770f160a35c06149d04383d253f7524f9ea7f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8cfcdc09c29e9f53c1a198db2df6492e0cf5561a1db4a9157ad2073cd669e6ee"}, key_hash: "sha256:40f674b968ea322e757284964b7770f160a35c06149d04383d253f7524f9ea7f", last_seen: "2026-12-09"}

	"sha256:4163f727fd8992af19e5a2ee6efe7c6520573d4c08c70c0771053fef8906beea": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:24470c95b0f425ba986f5695d84d1739603dea028af9c7560fce58e252fac153"}, key_hash: "sha256:4163f727fd8992af19e5a2ee6efe7c6520573d4c08c70c0771053fef8906beea", last_seen: "2026-12-10"}

	"sha256:4177d2126546fa298eb86152222b5b8adc3e1c7e84321ebb314c1c5b7e06da51": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:27adb26a98a4a88d8f2de0fdfef0e66a682b0a8a80b36a8e8c61997edc7bbf5e"}, key_hash: "sha256:4177d2126546fa298eb86152222b5b8adc3e1c7e84321ebb314c1c5b7e06da51", last_seen: "2026-12-09"}

	"sha256:41936f2feeefc84c59c66c8069c661ad2fee516ef80b242c5bd05e443d5b2e26": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fd9a1808c64169965120d549a4d231470ee40ad26a29eda787e22c85b76611a3", epstein_exposed: "sha256:bb52b5de1df95d4a176457b5749df8486dc551645f09bed05ca8a211447525fe"}, key_hash: "sha256:41936f2feeefc84c59c66c8069c661ad2fee516ef80b242c5bd05e443d5b2e26", last_seen: "2026-12-09"}

	"sha256:419d3fc5f04f6211f227e3e6d805647c3261cf19a06c98319da60a48a437bc48": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e9b6cfcd2aa67cedc1eed1bbf7e273514692320e0f5d8f26e69b85786ee306a1"}, key_hash: "sha256:419d3fc5f04f6211f227e3e6d805647c3261cf19a06c98319da60a48a437bc48", last_seen: "2026-12-09"}

	"sha256:41a807dddedc377fb3ab7f565dea1e90c7743d722130405e25f4593203efa6d7": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:41a807dddedc377fb3ab7f565dea1e90c7743d722130405e25f4593203efa6d7", last_seen: "2026-12-09"}

	"sha256:41c3f5995fe42726615cc9fdbe910781b30dc9a2382a4e47c19ab22da69b77d0": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:17a0b0b5c75614622af4d176b8ac674ee912cd58d7cb2eb9130413eb9a2b5afa"}, key_hash: "sha256:41c3f5995fe42726615cc9fdbe910781b30dc9a2382a4e47c19ab22da69b77d0", last_seen: "2026-12-09"}

	"sha256:41cb0051605cf01d5bd67a6b38d28a9ee60e302ccade3d6c90b18302825a1b02": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:14b66b69f53f62cae545a8216516f41b0085c9c38f19783e6de92d2672927970", epstein_exposed: "sha256:09a92302f475ce9fa3e1c467fa539897da4d2f4cd99ba5c7f9bfc73b83e99042"}, key_hash: "sha256:41cb0051605cf01d5bd67a6b38d28a9ee60e302ccade3d6c90b18302825a1b02", last_seen: "2026-12-09"}

	"sha256:41cb1977c499c6a423459c9058beddabc7b4e2852be603839d751aea8ed50250": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:39f8b3229a324efd0f324394511dba172df9cf2c1521c1770cbd90b871af860e", epstein_exposed: "sha256:62a45f878c65d92ba30bc4e8e47c71d2cf2d6d218710cb1bc6fd2a0372c8ee79"}, key_hash: "sha256:41cb1977c499c6a423459c9058beddabc7b4e2852be603839d751aea8ed50250", last_seen: "2026-12-09"}

	"sha256:41de80d5610a12add260afe95e51d72157f331ceab82458d2b7596f1816877bb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c2f66e5c6e606d589f5f679c156b36522c2fb5f8b99e54c4854839c291285838", epstein_exposed: "sha256:f7bc0b3463282a2c820f95191e9509c6ebd6ec6a1e96e3f98f6b4e2d649a394a"}, key_hash: "sha256:41de80d5610a12add260afe95e51d72157f331ceab82458d2b7596f1816877bb", last_seen: "2026-12-09"}

	"sha256:41e04ffa1f9b6e4c3d80fe3898f42dcdebd97e143fd0d9cb62ce4fe687a4e0b0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:30c709d5ea6ca2e4918ad5364b3817689ad709317674437a5e856f8a690fb944"}, key_hash: "sha256:41e04ffa1f9b6e4c3d80fe3898f42dcdebd97e143fd0d9cb62ce4fe687a4e0b0", last_seen: "2026-12-09"}

	"sha256:43067c900c7344327ff1b86ed711f70c15ff403e712e826be9bf574ef299ac16": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:57e1e057a03a86afba40f15130cb346253f72de0d2bc3149607f61fed16d7992", epstein_exposed: "sha256:bc33dcfe1e3fcf17e0bc7ee5ae3baa5c4e391273021030d5f49998a1320c6cb4"}, key_hash: "sha256:43067c900c7344327ff1b86ed711f70c15ff403e712e826be9bf574ef299ac16", last_seen: "2026-12-09"}

	"sha256:43312dc1bd557f201a320fcc8b56dbace023372867de3275ad03b0dfa07ea36a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5353cebc4295d6d9b89e9a8dd29b15059f7927a1fff1c9727b401554edb3e60c"}, key_hash: "sha256:43312dc1bd557f201a320fcc8b56dbace023372867de3275ad03b0dfa07ea36a", last_seen: "2026-12-09"}

	"sha256:4345e4466d0bb19ad5d7dbe85ef50789a9690d7902bb384166a31ac3fc598a29": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d5181b59ec7f28db5733688c053de1d8f1eecb80097241fbd1eb8cccdb685020", epstein_exposed: "sha256:86298f4e7dac90af3bc9caae724a328470bf02150436b882b1ef4c1dea20a025"}, key_hash: "sha256:4345e4466d0bb19ad5d7dbe85ef50789a9690d7902bb384166a31ac3fc598a29", last_seen: "2026-12-09"}

	"sha256:4398257ccfc9dcc6ed753fd66878570f65feb3829eaa85590e2b1d0b2a17e3ad": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:4398257ccfc9dcc6ed753fd66878570f65feb3829eaa85590e2b1d0b2a17e3ad", last_seen: "2026-12-10"}

	"sha256:43d6bf5ea5dea7c7c3d2c44c7123be8904706da5e9c86c2b8da27e2e5a56143b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e70356d0d26cf0de303373127d222ac4a917739418a24d0fef344374190d44d4", epstein_exposed: "sha256:df11f5af5cd2377109a9432682d6b152b63a9fd4c7e8d3084d46695bed42dace"}, key_hash: "sha256:43d6bf5ea5dea7c7c3d2c44c7123be8904706da5e9c86c2b8da27e2e5a56143b", last_seen: "2026-12-09"}

	"sha256:43d9e17b09d7bf32db31e30f40ba6294a7882891d63f1e2657dd1b512f7c3ff0": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2d1a550968e5af7e8ea0fd69ccc48142dc24702acea59c8b470578e1f900f6b3"}, key_hash: "sha256:43d9e17b09d7bf32db31e30f40ba6294a7882891d63f1e2657dd1b512f7c3ff0", last_seen: "2026-12-09"}

	"sha256:43fa3789ca33d51012fa9d03c9722af7491cb1c602b9d8ee129538c6bcaad7d5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9205249bc316977aab3a43f25571a84ea02c2d18597275f8b74ccf24ec707f0f"}, key_hash: "sha256:43fa3789ca33d51012fa9d03c9722af7491cb1c602b9d8ee129538c6bcaad7d5", last_seen: "2026-12-09"}

	"sha256:440886796ad37f82c9cc74bf7eeb1593216aaaebe7431c4f816b7f3f01ef7683": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:156d7490febf7b010dab36dd546e65cf407f8d320d2d02c8be5fdb8948adb169", epstein_exposed: "sha256:d33f41c6a5bd839e7ff83799ae0441fd10359c60d56047f2c1c0c343726f29ca"}, key_hash: "sha256:440886796ad37f82c9cc74bf7eeb1593216aaaebe7431c4f816b7f3f01ef7683", last_seen: "2026-12-09"}

	"sha256:4412de5b12680e11bc42c3a10e82a4852d2d044dc321b8e4c6eb124c41e0cc20": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:53ed2b5baf352d68fb2f318d2362b6aa16d721ff060fc41a9d57b05cff81596d"}, key_hash: "sha256:4412de5b12680e11bc42c3a10e82a4852d2d044dc321b8e4c6eb124c41e0cc20", last_seen: "2026-12-09"}

	"sha256:4424984f110ae418043fabea35def832f290a96d03cccbbbd296a54c215c3c0d": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:4424984f110ae418043fabea35def832f290a96d03cccbbbd296a54c215c3c0d", last_seen: "2026-12-09"}

	"sha256:449d0c9dde9c64b7f2fc66212cd14efbf5f6659bf08fe14d8a74687b45573bbf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:61ccc839cb8497efab50f48b7459072152834d80a5266e1c83a998dbf85c17b7", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:f4bae7df3e52304cc8713a8b890361f4179573df1ab96ecef6aa38dc8558a632"}, key_hash: "sha256:449d0c9dde9c64b7f2fc66212cd14efbf5f6659bf08fe14d8a74687b45573bbf", last_seen: "2026-12-09"}

	"sha256:44ad7596abcd7e41ebb10a0b7295191253ce731ff3224c633c4c36f53caaf5ce": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3035fd923d7ac7da0ddb291ac952a39169f73d098ccea372d8defcb9f37f01b8", "doc:house_oversight": "sha256:a0d1ab345049dadd166e6756890cfeb0b7bff47bc38d88e30abd2cd94cecba31", epstein_exposed: "sha256:afa083c1baab4a7175172286160b6e3c33ee87af322cada25445dc9bc520d3e4"}, key_hash: "sha256:44ad7596abcd7e41ebb10a0b7295191253ce731ff3224c633c4c36f53caaf5ce", last_seen: "2026-12-09"}

	"sha256:4517db738529ce9d5ef44682a12b70aaaf61f89277c45799a7d51783f9ff32c1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d9e02050eb71bb94dd49de0ffba09fc64b5eca28357eb8709b30c9a0aabdd665", epstein_exposed: "sha256:db692b56dc3009308de5b53b3ee1b5415ffde903b6422e6b12391d74ed20b42d"}, key_hash: "sha256:4517db738529ce9d5ef44682a12b70aaaf61f89277c45799a7d51783f9ff32c1", last_seen: "2026-12-09"}

	"sha256:4519737e096dc8953ba8b46b1b00551b1b842dacc004ab6339d5094ec1fc0c9e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:902f3b6a71de612dea8e6c898d8a9d00eeb839ee98571a4c0814d4ec59e6596a", epstein_exposed: "sha256:e27ac92bc236013a29a1a19aa0d3c1cf81394bca69da69e99caa2165a1c5ca32"}, key_hash: "sha256:4519737e096dc8953ba8b46b1b00551b1b842dacc004ab6339d5094ec1fc0c9e", last_seen: "2026-12-09"}

	"sha256:453f269f83a800ef523ebf3afe4ac975f729dfc52bf5136efb3cbf72bd179381": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:8d23d0c3ef810409e3b18fb6250bf16b7410b03253d988861580f0e5555a0b1b"}, key_hash: "sha256:453f269f83a800ef523ebf3afe4ac975f729dfc52bf5136efb3cbf72bd179381", last_seen: "2026-12-09"}

	"sha256:45624339ebfd215de84d7572ee332152fdc0dad80ef1a67435ed6fe807e339b0": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9a7ec34dd5587930c9d797ec8f5a4d31355e45d42d06e0a5bc5bfeea4c3d3806"}, key_hash: "sha256:45624339ebfd215de84d7572ee332152fdc0dad80ef1a67435ed6fe807e339b0", last_seen: "2026-12-09"}

	"sha256:45709c2dbfbab56a4e141e9b39ce320c5388253328a8db253383d4d7378de75b": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec", epstein_exposed: "sha256:f8434a529cbbb09ea21a0819e0d466904ddcb340cc2cfe0eeb373e681eef00f3"}, key_hash: "sha256:45709c2dbfbab56a4e141e9b39ce320c5388253328a8db253383d4d7378de75b", last_seen: "2026-12-09"}

	"sha256:45b1d5f9b874249e658fa01b8f5775f75aa75cb4eeda635d6da0cabba931d8e7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7ae1a3812f63be984715d1166852a7c766cb95509f2ee216417a0bb28f5e3567"}, key_hash: "sha256:45b1d5f9b874249e658fa01b8f5775f75aa75cb4eeda635d6da0cabba931d8e7", last_seen: "2026-12-09"}

	"sha256:45cf7cc0d2f0b0fc05c93451519010961b7e2887e5601578476fdbf32cb13448": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:7623e70c3eec5ef1e84497550620124efca00a28a1be45fa3516537ad49bc2f0"}, key_hash: "sha256:45cf7cc0d2f0b0fc05c93451519010961b7e2887e5601578476fdbf32cb13448", last_seen: "2026-12-09"}

	"sha256:45d7bc8d2b157718005c3451c3e18cf22d35cc2af71eede06e7a6031ecf1acf7": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:45d7bc8d2b157718005c3451c3e18cf22d35cc2af71eede06e7a6031ecf1acf7", last_seen: "2026-12-09"}

	"sha256:45dbf82021ca612554e228d0dda89b7baffa89d579534f405d9ef662d8460e3d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:662d036b216bc3b0278e6d85def6d2f3d2761ffc0fd95cc92f17426ee3e6540c", epstein_exposed: "sha256:f26080445f59da037d15429666893ba646ec505f8734c0338f1e231db95a800f"}, key_hash: "sha256:45dbf82021ca612554e228d0dda89b7baffa89d579534f405d9ef662d8460e3d", last_seen: "2026-12-09"}

	"sha256:45fee488dea66cd1cbb8c7d1a957cd6748fee3ca9110c8e289a9fe9292d425db": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:cd94ea54313d8e1936418a9114990fb82d54ec8c7c1a12ae5e1e23236ef13cc0"}, key_hash: "sha256:45fee488dea66cd1cbb8c7d1a957cd6748fee3ca9110c8e289a9fe9292d425db", last_seen: "2026-12-09"}

	"sha256:46346f4ba45008fb5cb79b20ae7d91ef4437663df457ded3445a73bc230372fc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d08f7e30940460e1d8eb60338ffd4dd3f6732666826f4f425fd2de5fe678c439", epstein_exposed: "sha256:254ef079ef1db8121f3df81c66995279c19ebb31181e57937d3c9ffd3a6962b1"}, key_hash: "sha256:46346f4ba45008fb5cb79b20ae7d91ef4437663df457ded3445a73bc230372fc", last_seen: "2026-12-09"}

	"sha256:463621c5ac08dcacb08765f550e7334ac4ba0c9bf76289e204d20affc7d098d6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0c83e9628100e02499343678c0b6395529550a79bf481b06ac934fa1e54fbc56", epstein_exposed: "sha256:a3d40d252b150a6ad01f85d85599af94750b4a3f200437f2b2e9fa106aa8a729"}, key_hash: "sha256:463621c5ac08dcacb08765f550e7334ac4ba0c9bf76289e204d20affc7d098d6", last_seen: "2026-12-09"}

	"sha256:463f10f3526c01a6167ca2487f40b207b7472ae2dc6fea21427ea6486f95abe7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:eb187cd7dd46f6b9e35d91f371822fe49f284cdeb47790a800c6009af8ba5e72"}, key_hash: "sha256:463f10f3526c01a6167ca2487f40b207b7472ae2dc6fea21427ea6486f95abe7", last_seen: "2026-12-09"}

	"sha256:4647101e37e72fc85a6373c27df5dd7bfe93c3a16b365e6bd5e09d3c4fbbc752": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3791e456b64664d7757ed1a3adbb4da56c8c526898a81424589d06b7e3b16690"}, key_hash: "sha256:4647101e37e72fc85a6373c27df5dd7bfe93c3a16b365e6bd5e09d3c4fbbc752", last_seen: "2026-12-09"}

	"sha256:464e37aeab6cbf49658ca961dedfe905cc3f3309914b0ad084ef1de383c84eee": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1b2c2805a10d6bbd0171b284c5afa9108a449d3e4226421199d2c777ddabd3c", epstein_exposed: "sha256:1a7d60b7c1d8652817ae7754d9c1acf6c474f6bb1d3c8ba2319255048cc96ec1"}, key_hash: "sha256:464e37aeab6cbf49658ca961dedfe905cc3f3309914b0ad084ef1de383c84eee", last_seen: "2026-12-09"}

	"sha256:46803d4fee23052c0279566956fce541d734d582ee8eef52d55ed158e6382a5f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:694782b10087c5f78100ca509910176a70a2fd81e2bd883619b7ee974459e7e9", epstein_exposed: "sha256:1bf4829d1122ed833163ba69894f44c0d96f63f62d721aa33d4afe4b315c9830"}, key_hash: "sha256:46803d4fee23052c0279566956fce541d734d582ee8eef52d55ed158e6382a5f", last_seen: "2026-12-09"}

	"sha256:469d6775b1c1f7310934d19f31e81fa34f7d7b0f6a0e1007cb0181a6427aee20": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:683e6e803ca5afd8182faf62bbbef9ac453981e387e98e0dcf482712b489c177", epstein_exposed: "sha256:345d5cb7a42427ceb2a5ef19ec3e43f313cb36b7f09bb2052b43518258d95673"}, key_hash: "sha256:469d6775b1c1f7310934d19f31e81fa34f7d7b0f6a0e1007cb0181a6427aee20", last_seen: "2026-12-09"}

	"sha256:46e5091f3ed71399c560d4d44ac1f2086389577f761072007526ee3c91ba4b73": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d3600ef956f88d7f55aef684dd200b98fc1031d1617245dcf4278090fd8d4c0e", epstein_exposed: "sha256:70dce27b86084c307632e2d62e8c5fea1515b5063c2e60ac04cddcf67458f1c2"}, key_hash: "sha256:46e5091f3ed71399c560d4d44ac1f2086389577f761072007526ee3c91ba4b73", last_seen: "2026-12-09"}

	"sha256:475af7c7f09943bfc71000726b1e70879bb65de7625f204732d781d5c6253909": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b890e9e389975aace5b24e96999c02a54a2fd9a88826a7ac04a9566f22d80806", epstein_exposed: "sha256:e5c76cf81e4070c986ee3eccfb88eb5401d177845dd6be1e9174dfa2ede3af28"}, key_hash: "sha256:475af7c7f09943bfc71000726b1e70879bb65de7625f204732d781d5c6253909", last_seen: "2026-12-09"}

	"sha256:477a9c6ccb21bfd1f0362d31414d4d4deadc68075f4ebdd3b06197eb5d1e59d7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:3cd11a4b9fb90613617aaaf8681c40574d63d7cda43e219c793f04e13444867d"}, key_hash: "sha256:477a9c6ccb21bfd1f0362d31414d4d4deadc68075f4ebdd3b06197eb5d1e59d7", last_seen: "2026-12-09"}

	"sha256:4793604fb48eb705d1792ba0921097bdf66abd7f71dde49ffd693769a9d11d33": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:355396878931e7f9451b0f7497e76dffd4c35fc115ce1ccdfa20258a66e54e4a"}, key_hash: "sha256:4793604fb48eb705d1792ba0921097bdf66abd7f71dde49ffd693769a9d11d33", last_seen: "2026-12-09"}

	"sha256:481cff5c42ee60539783686af203488b19608d9a98cca7816d66ae95cde7ff4e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:54f92be09f8718330a287def2c2c84d11db8c3a8b0ef5de652e8504faa086937"}, key_hash: "sha256:481cff5c42ee60539783686af203488b19608d9a98cca7816d66ae95cde7ff4e", last_seen: "2026-12-09"}

	"sha256:482f3d8840344c1088ba96817b6a35a2b5490d50253a8c4677fdec77fac6c1c5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:afb25c0c0e3364922a21c50a64fdaca59adef11b96fb85b26c95a95860ebc53d", epstein_exposed: "sha256:638ad65c9407f6db21ead899b3421da0e835376de3729165a90233a1b0990961"}, key_hash: "sha256:482f3d8840344c1088ba96817b6a35a2b5490d50253a8c4677fdec77fac6c1c5", last_seen: "2026-12-09"}

	"sha256:4834cfa69aff33e3b95cd2e5fb5696460145e3bbc2bbca85503c1561aafb24e1": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:114d262bc6e73f42ddaea6eba5c3ce8ef762d8e420e5ab0a8a3320b72cd3039c"}, key_hash: "sha256:4834cfa69aff33e3b95cd2e5fb5696460145e3bbc2bbca85503c1561aafb24e1", last_seen: "2026-12-09"}

	"sha256:484ba7cfb5b3b487916e34612a4f082968afe9004a2662d9954ee0b76c52f298": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6565daca27444982dd387d4a1704ce3e48c9f876423e350e37ff7384f9e85608", epstein_exposed: "sha256:47c9191ab666c99ef788d44a6890d50399e90701ad2ba526ad93b7eb7ac9dc18"}, key_hash: "sha256:484ba7cfb5b3b487916e34612a4f082968afe9004a2662d9954ee0b76c52f298", last_seen: "2026-12-09"}

	"sha256:48754005254c146e7d2049d3428c14167251691f777d0940fc96b9f59671c758": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c2d580704e08565252a35d08774aa326559bedc353c16da4446eff071534ac99"}, key_hash: "sha256:48754005254c146e7d2049d3428c14167251691f777d0940fc96b9f59671c758", last_seen: "2026-12-09"}

	"sha256:48992915294ecffdc6c80c9aee102d5691c197e7646e7d83a3374d770c2810e5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:78c26635b7b19de961a498fc7982c5521914d1d9baaf2cb89adfc813270c1326"}, key_hash: "sha256:48992915294ecffdc6c80c9aee102d5691c197e7646e7d83a3374d770c2810e5", last_seen: "2026-12-09"}

	"sha256:489d58033843cf2b8082e2ea4aaa4ff377d83a8d7fc8805375bf9a8473ceb7d5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7c373b0ce00b9e4143ee3b22845b427d4749f1a941ac35427d96ab5a79fa6a50", epstein_exposed: "sha256:b42f7c95cc05bbf319d52700e995d9d348859b142b9f8aaeec070732efdbf756"}, key_hash: "sha256:489d58033843cf2b8082e2ea4aaa4ff377d83a8d7fc8805375bf9a8473ceb7d5", last_seen: "2026-12-09"}

	"sha256:48f48b10507454e77650cbe80041886ffbf52e525d7ed50ce43d871dd1e47b47": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:0cbbba96514062273f99297725c5ece5b4169647828da83062c1d5159325b926"}, key_hash: "sha256:48f48b10507454e77650cbe80041886ffbf52e525d7ed50ce43d871dd1e47b47", last_seen: "2026-12-09"}

	"sha256:48f83dfbac25e159d6c50e77c826252285843c15f398823a8fa2657c39d8c667": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1dfc503507cd92654730a2ef8d17fb18107a955e25f897928b076df740f64c2f", epstein_exposed: "sha256:6e5d169078e96b66ecdfd8c368f1d3d9b04d559f69227a20ece26e25799e75fe"}, key_hash: "sha256:48f83dfbac25e159d6c50e77c826252285843c15f398823a8fa2657c39d8c667", last_seen: "2026-12-09"}

	"sha256:49143ac1ee30b4baa42c9b189ab542fe229899b4392bf92fbc1f349168725d25": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9"}, key_hash: "sha256:49143ac1ee30b4baa42c9b189ab542fe229899b4392bf92fbc1f349168725d25", last_seen: "2026-12-09"}

	"sha256:4932c3085b901e44fd51d969d0eb24f8eb361924c2cc56c21994fcceef99c4ca": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e60e875025b8bd3817dd4b6e7e1b5b4717386118795d351e394472a2482353de", epstein_exposed: "sha256:793db9b8957ed19876623f7dc04a350905a68ab1e3f3c15d6b7f8bbc3be9ab54"}, key_hash: "sha256:4932c3085b901e44fd51d969d0eb24f8eb361924c2cc56c21994fcceef99c4ca", last_seen: "2026-12-09"}

	"sha256:49403043f882f311bac9a4ac53bbbed229bac0aa32c4ad87e0ebd40aff6ff59e": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:49403043f882f311bac9a4ac53bbbed229bac0aa32c4ad87e0ebd40aff6ff59e", last_seen: "2026-12-10"}

	"sha256:49a9eb226b4bc9f04e61f884748ec4e76ae91e53489f34bfa2cb8f051beec495": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c7a68dfce58f974b4abfd551ac1d416704d48c3e8c7754670bc0f78310b68f59"}, key_hash: "sha256:49a9eb226b4bc9f04e61f884748ec4e76ae91e53489f34bfa2cb8f051beec495", last_seen: "2026-12-09"}

	"sha256:49b30acbc3ddf7ab002f754add0d51ab00695fe5495158406483481300d73ad7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:911e8d2c952bbe032dfa7750d0a232fb6425d297c999d24f93e4beaa601c65aa", epstein_exposed: "sha256:e6d25c54d5d9a1657cf65779a0c51e34d757cb571ae662d4a6626d18b1e062a9"}, key_hash: "sha256:49b30acbc3ddf7ab002f754add0d51ab00695fe5495158406483481300d73ad7", last_seen: "2026-12-09"}

	"sha256:49f1cebcb0e1c536a47049da6ecde6339f4ae431d940e9c9b67555072837b8b2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b8386e67043e8507de5dd0c3fbc40bda7325adee1d2d1314b830405aff8026d4", epstein_exposed: "sha256:c8c60f19eae862cf28730095acffb7ca869cd3c09803b331754d3d214e0d793c"}, key_hash: "sha256:49f1cebcb0e1c536a47049da6ecde6339f4ae431d940e9c9b67555072837b8b2", last_seen: "2026-12-09"}

	"sha256:49f3dac8638abded5b335577c670c1badb3d6a1ad4ca348429dd0f97bae232c5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3ff4265cc21fae628efd12ccf21a6b6981089d9976aa83d734833eb48d6c04c0", epstein_exposed: "sha256:9462c60a41238bf5ae758a17c1bb9b5992604b125c529e84a000eba7d9582505"}, key_hash: "sha256:49f3dac8638abded5b335577c670c1badb3d6a1ad4ca348429dd0f97bae232c5", last_seen: "2026-12-09"}

	"sha256:49fe7b640be3331a04dcd821eb08dc5416e4fc90ec9263927c28f6526e264926": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b135e645aef8561bc4eab874aa47c373180aa9f0c1a3dd9fc92deff337425b9a", epstein_exposed: "sha256:be294717ef1758f3cface47d57606414730f6edb65aebc3389fac07904a1b70e"}, key_hash: "sha256:49fe7b640be3331a04dcd821eb08dc5416e4fc90ec9263927c28f6526e264926", last_seen: "2026-12-09"}

	"sha256:4a5e31bd9b36b191fae19371e4b67a3fe4f4f062d300cb6c994a598f0f4e3e71": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59f801f669c371eff0298e79e1735af4323dc369c9f4a643e7e4852ba8d139c5", epstein_exposed: "sha256:9040036d2af5a4e98f01033cce5941b504fe6735b66946ae4311a7c462fc4e1d"}, key_hash: "sha256:4a5e31bd9b36b191fae19371e4b67a3fe4f4f062d300cb6c994a598f0f4e3e71", last_seen: "2026-12-09"}

	"sha256:4a7c5f60afb696f828088c8970da06a4b801b1378b19eb6e143751e8f12187ea": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:268767e456b2ca593073b3ad735752514afa3be918abb3d1b15330632455d472", epstein_exposed: "sha256:a3fd918d552c31b91ff849f603c60b77e520b5e77c9d8e79161f2357e0bf9723"}, key_hash: "sha256:4a7c5f60afb696f828088c8970da06a4b801b1378b19eb6e143751e8f12187ea", last_seen: "2026-12-09"}

	"sha256:4ac51eab1db17fb8b82fe8cbb1368340365df122d8ea3551ed187004656dae1b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:6a50660cd66902f89be04be9171b8308635b5981a099d3bf05afc860075159eb"}, key_hash: "sha256:4ac51eab1db17fb8b82fe8cbb1368340365df122d8ea3551ed187004656dae1b", last_seen: "2026-12-09"}

	"sha256:4aff7c9c3c1d2e7b3033c8afb30bb82f7a555942c43ef361c7e9d179adde336e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d09c815372b0b5ac95ced231fd5d78f83ca98d13ebb4cccb6353356ddf55f1be", epstein_exposed: "sha256:c6c6d890324def2644a798272e4ef6277b774a7e8ada62c509e0d7e4389a7172"}, key_hash: "sha256:4aff7c9c3c1d2e7b3033c8afb30bb82f7a555942c43ef361c7e9d179adde336e", last_seen: "2026-12-09"}

	"sha256:4b3686d85d9a074ef715e5280355df7a8a6f4fc8814575ea599812bf3c1ae038": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7c57319fd8fcfe171c0b8b4f5939f90176907b50995370d74d8981423c6c78b9"}, key_hash: "sha256:4b3686d85d9a074ef715e5280355df7a8a6f4fc8814575ea599812bf3c1ae038", last_seen: "2026-12-09"}

	"sha256:4b39ab2654e857457be28f4b160851d9d98aa10798cc24edca82ed56223cac55": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9b118b3dbed4bdd493de4c57ca0a80e4bbc55222fad4a0c636af06d516a99cb8"}, key_hash: "sha256:4b39ab2654e857457be28f4b160851d9d98aa10798cc24edca82ed56223cac55", last_seen: "2026-12-09"}

	"sha256:4b8c7aabc80ba06788f295a90dd7dba690fc8b5f14ffa5eb9fb086c81891fbea": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4866f16321f0e19cb5116179b3fc31e97396679ca11b8c273f722f26495d1ca3"}, key_hash: "sha256:4b8c7aabc80ba06788f295a90dd7dba690fc8b5f14ffa5eb9fb086c81891fbea", last_seen: "2026-12-09"}

	"sha256:4b906516da02f8a1b293e49e2968adc39bb8641ff8e06faaf1d1a344258202e0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8fd984c6f0a6682434d90e8a7f61325e475bbfdc4a3f2429131c05d19902e558", epstein_exposed: "sha256:1a8e2aa13b75da162cd338a856c9e9701dcd4146932cc9c0309bd362ec4c924f"}, key_hash: "sha256:4b906516da02f8a1b293e49e2968adc39bb8641ff8e06faaf1d1a344258202e0", last_seen: "2026-12-09"}

	"sha256:4b9db146aff6ae38bfbafc591169c738be57525611fd2d92e78142d23e0e0911": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ccbb8325e4aeddbdcbd796ef31a06cccda5dc8c8c57780e11d4396f856dbe2bd", epstein_exposed: "sha256:4489d8fc6e5023be4a7df565c2bc664cfbfe8ef3227cd6fa87f3aaa81a0a60ba"}, key_hash: "sha256:4b9db146aff6ae38bfbafc591169c738be57525611fd2d92e78142d23e0e0911", last_seen: "2026-12-09"}

	"sha256:4bc27007cdec50ea29686b55f5f447b6150a4131f92c251a8a91171bc6085eac": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2c603354345864f9af288509ec3c735b339f1a0e4ab52fc716f6f4c972a4f65d", epstein_exposed: "sha256:e8739a958d594cdbd47e0029322a3de0942b1e471b52c3483819cdedb4f52d71"}, key_hash: "sha256:4bc27007cdec50ea29686b55f5f447b6150a4131f92c251a8a91171bc6085eac", last_seen: "2026-12-09"}

	"sha256:4c0339322f460076f81cfc753a8fe6d5f9462fbf1070f616dd21f00424d807f0": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:54d16a0951e8ce186140dee8155952fc25c397c53bb4055e890dfb128e99d3ac"}, key_hash: "sha256:4c0339322f460076f81cfc753a8fe6d5f9462fbf1070f616dd21f00424d807f0", last_seen: "2026-12-09"}

	"sha256:4c062656166b008f4473154f9ed0ac0892875a24c01d2ba628ddce6eafef5671": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fe398f45162998e9c602ebc445aaaa21d075d78b3ff3600acc9f714f6fae5d6f", epstein_exposed: "sha256:5749c9dd1724dfb290f9119269e4828bb5a99bfcc65680d5949103bebcc913a8"}, key_hash: "sha256:4c062656166b008f4473154f9ed0ac0892875a24c01d2ba628ddce6eafef5671", last_seen: "2026-12-09"}

	"sha256:4c08198c5ff944c6f0ae884c0b71519578376e1dea3659a8317d37778cb1063a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09728fc51b66e94a4fdb705741ddc95cd7e36beefa55fdccb048a8c9d646a82b", epstein_exposed: "sha256:93f15127c4db2e5018e3ac703dd1b5b449199c1f2b8be1bdc2c024460b514cce"}, key_hash: "sha256:4c08198c5ff944c6f0ae884c0b71519578376e1dea3659a8317d37778cb1063a", last_seen: "2026-12-09"}

	"sha256:4c42fbfab4b4f0b5c60c6bbed5a7725fea18a33ad31b6bed620228afc411b4a7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:20d443a5306972d81f5d6629f44bb078289315ede4465cd55361077a950a8212", epstein_exposed: "sha256:6e40fa1c8c88ab4d1b45a1a2fbe9bd3a0090f4c9f0d1f80e626be497c8eaa998"}, key_hash: "sha256:4c42fbfab4b4f0b5c60c6bbed5a7725fea18a33ad31b6bed620228afc411b4a7", last_seen: "2026-12-09"}

	"sha256:4c5c9f695cc9767bc9ae3a688bfe4eb5cb13fbd827a87296b210121a8f079e5c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a576e112b7f7918f31d56de4ef157baff27786d7d624b2723d7e81b0511f55a6", epstein_exposed: "sha256:e682daa35d3cbea958333ec2deb40a19c8591cd28c0bea401b853e43904eb8b7"}, key_hash: "sha256:4c5c9f695cc9767bc9ae3a688bfe4eb5cb13fbd827a87296b210121a8f079e5c", last_seen: "2026-12-09"}

	"sha256:4c698fee4c21ed5b7d95bf2bc36d732407445a84304bc2fd9e2c8342ccf395c9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3dc34ae7b78d1a98a782a468df6f46db31e398e7cd348a5c6ab990a5b91cfeca", epstein_exposed: "sha256:57ef8832252815fcec01a5c789dc5d0c4f336b05f11f76f728e803d3800fa102"}, key_hash: "sha256:4c698fee4c21ed5b7d95bf2bc36d732407445a84304bc2fd9e2c8342ccf395c9", last_seen: "2026-12-09"}

	"sha256:4c9b816ca23e5a3f9e69664d5a3ce88f19db50ada0b8f28f64281e007fbcf94a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:60dd8f2ee7ba365ea9c794f04ba683370144ac763825a1158107e488306be93c", epstein_exposed: "sha256:f8ecf5785a882f4385384b8c3def5a45fd8fd954d5a15ccdec926fcc2af46ce3"}, key_hash: "sha256:4c9b816ca23e5a3f9e69664d5a3ce88f19db50ada0b8f28f64281e007fbcf94a", last_seen: "2026-12-09"}

	"sha256:4ca374d89d8a37e9c5fddcaa6f93ac4b3202a81a903182c41c8e95020d43b843": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2b84a46bf1847d5597973f6b645f74efb3d7f80bb4215542f00d201bdcd87358", epstein_exposed: "sha256:e532426d9e2a84d379968293faa2f85abc1e4a6dfdb1c4ef087ce64788aa2d30"}, key_hash: "sha256:4ca374d89d8a37e9c5fddcaa6f93ac4b3202a81a903182c41c8e95020d43b843", last_seen: "2026-12-09"}

	"sha256:4ca42fb1ff8e22cb1e2c96e89685aa991af6aebe6053c09956c5e567cdfaae72": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fc8fa8e7e23008048a84f94af29bd9b0c334021a9fc308df1d17646d64cd6583", epstein_exposed: "sha256:efe6a11346721aa6aba72a5b584aec7448ee4dd00d4e47b71a11071ef65ed387"}, key_hash: "sha256:4ca42fb1ff8e22cb1e2c96e89685aa991af6aebe6053c09956c5e567cdfaae72", last_seen: "2026-12-09"}

	"sha256:4cb6c6828aa82645779e1a9a9d85d31541d59521d9f7c83e5ed24641445433b3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0fae6f08003292cb49d58436082ff2e08e4db53619f8fd8727ddf9e68c16a890"}, key_hash: "sha256:4cb6c6828aa82645779e1a9a9d85d31541d59521d9f7c83e5ed24641445433b3", last_seen: "2026-12-09"}

	"sha256:4d319edc071a1e812e31c1cc2d095a64746ea3ffa62eaa09e52f265c692fe088": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3131d6678ad37b19fa9b32c204d9c979b16d5b55ea731fcfcecb137700a97671", epstein_exposed: "sha256:9a9cfc276823054909db4b539810caeaed0ebf42148d3344dfbb039d29bfdad7"}, key_hash: "sha256:4d319edc071a1e812e31c1cc2d095a64746ea3ffa62eaa09e52f265c692fe088", last_seen: "2026-12-09"}

	"sha256:4d37c8c17ad09ee89abbc75c9cc8e6102cb1ff9c135f929f15b3d816137139b0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0bcb99974666d24108b6684b98491ab55b9f11f6ca80ffac6ffa9b716a012958", epstein_exposed: "sha256:a32b05959545bfaaaded2a92f25aae46ba81c8a049dfb5dbcffbc600db4ddb25"}, key_hash: "sha256:4d37c8c17ad09ee89abbc75c9cc8e6102cb1ff9c135f929f15b3d816137139b0", last_seen: "2026-12-09"}

	"sha256:4d46ce4d077c3ed574dff8bc691097b4b6b076ec3a16196a004b6ba66b468262": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9589a8b0f7e83037ef4cf1843170e815953e59c0ebfac340fa77df71230a4d4d", epstein_exposed: "sha256:36734600fb6e3c3f83558b55325b2d8627b9812797ea8c8646473949e3e25921"}, key_hash: "sha256:4d46ce4d077c3ed574dff8bc691097b4b6b076ec3a16196a004b6ba66b468262", last_seen: "2026-12-09"}

	"sha256:4d59d7d167adaa4c50a267d2e9d0e18910a4834ea44c59ca65b5d1875addf9f6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d521a1bb2779e297cbd0246bcc579d0388ad5a54c122a692fb577ed41311218d"}, key_hash: "sha256:4d59d7d167adaa4c50a267d2e9d0e18910a4834ea44c59ca65b5d1875addf9f6", last_seen: "2026-12-09"}

	"sha256:4ddce856fd48aec77a4474de7f8c1fd32344acbbac9ee0475eac6fff21ff2ca8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:36cdf873fcf7dcffef2c2669598ad0a59419c0abcb1f746a83db6122272ce213", "doc:house_oversight": "sha256:1067f956c344498fefd8a7199b0ff66a563b5b3f7c75961758376abff4792bff", epstein_exposed: "sha256:41d5152df35211afaf5930f0b0022bf49db210096dc715a666d0c7ee0fbe504f"}, key_hash: "sha256:4ddce856fd48aec77a4474de7f8c1fd32344acbbac9ee0475eac6fff21ff2ca8", last_seen: "2026-12-09"}

	"sha256:4e16bbd0ea86491b910e89be00a1c7065a97f733309861420c34d2d791d24e32": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2e310812c2cf9893cadada523649821813a97d671682922b3563e79ee3cb5a1e"}, key_hash: "sha256:4e16bbd0ea86491b910e89be00a1c7065a97f733309861420c34d2d791d24e32", last_seen: "2026-12-09"}

	"sha256:4e4fd351561bd9e88671cba20bc17bc8b3ed9d8b41939f7c4991151fd1d46abc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ef7da63bef9a42c3ece87f51c20ee1cedeb853011beb495e8ce6084d7e0ddf4b", epstein_exposed: "sha256:4ccf68ab2e0ab53a4566ec741b41ccab23eb4ac9f612964108e4aadb4fb34046"}, key_hash: "sha256:4e4fd351561bd9e88671cba20bc17bc8b3ed9d8b41939f7c4991151fd1d46abc", last_seen: "2026-12-09"}

	"sha256:4e5df0462969550ce0b2f8bbc4ec80b1980d9c42ae27173765e95312a80fee48": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5bdd26e1e50e98c19a7fa4376b87765dc6f878ca7a03165da106978c9e46ea03", "doc:house_oversight": "sha256:359d228cbf9a2226fe5213750e06061d8bbff43a01a5721841f10f44b6fc8b77"}, key_hash: "sha256:4e5df0462969550ce0b2f8bbc4ec80b1980d9c42ae27173765e95312a80fee48", last_seen: "2026-12-09"}

	"sha256:4e7008322396ac5d64fc7b097077454d82eab289d93b109928970aa478046535": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:632a76bb1d72f76ce96f6103be45fa723c3df17b22a6088f03e78f50695d6e24", epstein_exposed: "sha256:f77f86a24c15790411c3f7b54aa9a028d089ca6c09fb7e6d23dff9ea334f52e6"}, key_hash: "sha256:4e7008322396ac5d64fc7b097077454d82eab289d93b109928970aa478046535", last_seen: "2026-12-09"}

	"sha256:4e800468090738738c9b87507bd815ccced810ad1f2ff15f3ba233d53ffc2852": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c2419cdd37df78f4793fc6db6c51e695daf4d51614b54af69602c8e424d81cc6", epstein_exposed: "sha256:c581d5ec3ee6b7612276298a86bc8c62f85e50abe21ddf6740712513e54817e5"}, key_hash: "sha256:4e800468090738738c9b87507bd815ccced810ad1f2ff15f3ba233d53ffc2852", last_seen: "2026-12-09"}

	"sha256:4eaabae98c4b47cb78978f871e880e97451f77db7ae829241ba88bb16fe11ff0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:70f319cf44ddb5240f9acd31e84f2b9531cba13cc3335b2175a8402205686127", epstein_exposed: "sha256:fcb580bb5f77a80a0cc3d635bf102018cda3462bb8c02c0cb9550b7c385edfce"}, key_hash: "sha256:4eaabae98c4b47cb78978f871e880e97451f77db7ae829241ba88bb16fe11ff0", last_seen: "2026-12-09"}

	"sha256:4ece26c1b997cabc7dfb3be20dc6b129a46cada2ddb6ddb74500e4097d519f8f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d1a5f00b595b2c2139e986008404057d12dd4f91f3b09be3544b3a44a74e7b8"}, key_hash: "sha256:4ece26c1b997cabc7dfb3be20dc6b129a46cada2ddb6ddb74500e4097d519f8f", last_seen: "2026-12-09"}

	"sha256:4f1b7528ac4c49bc8451a3239512148177de57e83da4c61cbbf167ab45c1e280": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:037d1b488dee3dc6e1a5e1dd521109e7c07611030d370b86504ecf712bf33287", epstein_exposed: "sha256:3c2e2c6847d96063edb2aae9bd8121edba7c13674919da382afc0c65a10fab77"}, key_hash: "sha256:4f1b7528ac4c49bc8451a3239512148177de57e83da4c61cbbf167ab45c1e280", last_seen: "2026-12-09"}

	"sha256:4f468c44f7963f28ebf69024cc85e494437b41ec3380249a938ab5be03f077b9": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:648e4b9cbc49615be2b5797c550f7bed67963450d6ae3982f125cf199ecd6e55"}, key_hash: "sha256:4f468c44f7963f28ebf69024cc85e494437b41ec3380249a938ab5be03f077b9", last_seen: "2026-12-09"}

	"sha256:4f9348601af98ad0d1eb54bcb4330fc473333019da8fef54f1ed02ce530c7430": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:743de81be38739da6dea2f5c5e434f2af8866cbdee212862b9a351d7aa070098", epstein_exposed: "sha256:a7d3a2c31d1fbcb9c0d8c53da2f72fa3c7072d93cc5cedba1384b2de4e1a84d5"}, key_hash: "sha256:4f9348601af98ad0d1eb54bcb4330fc473333019da8fef54f1ed02ce530c7430", last_seen: "2026-12-09"}

	"sha256:4fac52dbc847267885e02a3f5c71262cc93c66a16d582c3bf0859934784fbbff": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:0df555149d6e82bd89609cde87dc507e00b128133fed6c9c4da5fe214e047dea"}, key_hash: "sha256:4fac52dbc847267885e02a3f5c71262cc93c66a16d582c3bf0859934784fbbff", last_seen: "2026-12-09"}

	"sha256:5097d0dbe2cd464311e83d715f7f965cdca0a2d4a03f1fa4eb3004244ba99618": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:5097d0dbe2cd464311e83d715f7f965cdca0a2d4a03f1fa4eb3004244ba99618", last_seen: "2026-12-09"}

	"sha256:50c18287b278cd5bc9fd734b4afc8163e93618690660c7c375e2d93c2589c265": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5539f187aed76ac47bfd3f391686faca95eaa5aca3c5be97ee9e98d7a3464482"}, key_hash: "sha256:50c18287b278cd5bc9fd734b4afc8163e93618690660c7c375e2d93c2589c265", last_seen: "2026-12-09"}

	"sha256:50d4267250ca05d738bc9bed5323ab674260c3b41b575e8c5931226f655d7185": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9edf741756d0af40b5de5250c8838eee561830eff904f53e479c9b18278c192e", epstein_exposed: "sha256:a66864b7ba3c7eb7bd478351d07ba51bd43ffc054b7d0039f56ed61b2d6081da"}, key_hash: "sha256:50d4267250ca05d738bc9bed5323ab674260c3b41b575e8c5931226f655d7185", last_seen: "2026-12-09"}

	"sha256:51091cd8d13958ff96010b08f5460ede2137b268ac49a17e69d55b9dde2b8f05": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:d597c059ae45accf5836486f7afec4206ea3b7c3c6cfe0a86e0c74d94426f183"}, key_hash: "sha256:51091cd8d13958ff96010b08f5460ede2137b268ac49a17e69d55b9dde2b8f05", last_seen: "2026-12-09"}

	"sha256:5117300c4930160717ba404019a400e40a5ed4f95597002fca68551705d39f56": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c72b185cf6bd10c37ad9ede6896ce98cab225d5e15bb24f737b11480722dd88b"}, key_hash: "sha256:5117300c4930160717ba404019a400e40a5ed4f95597002fca68551705d39f56", last_seen: "2026-12-09"}

	"sha256:51174776d6fa61ac63ef92d4ebba7db86ba05a8722f39a333408bf893ad43a9f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b4008e6473db3cce4624020c3b2bafe909c6e7ef939b32c6b535687be7067a2d", epstein_exposed: "sha256:9147487504c1bf77d07ceab8194b4f425d0c2ce3a7adb07aa09e76dc17f05fcc"}, key_hash: "sha256:51174776d6fa61ac63ef92d4ebba7db86ba05a8722f39a333408bf893ad43a9f", last_seen: "2026-12-09"}

	"sha256:512532cf1533cd23dac1921c6f0738a1fdfda863cd1ded7e34e60f2e43777283": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e009ebcad6d9b9d9a1f7d5a152ab6bb39bda1d3f30b658b261f776940970dcf2"}, key_hash: "sha256:512532cf1533cd23dac1921c6f0738a1fdfda863cd1ded7e34e60f2e43777283", last_seen: "2026-12-09"}

	"sha256:5151e17210402eacc5febc80127d188b0949106be652b2e4f793cbb95cd6941c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:899e1306b68256935e12588cbb8501f75e176b3cb9b26816d1247c6c55a63a60", epstein_exposed: "sha256:8d38a39ad5edd001d2fe4e1dd116156a480dc05024b13d869e07324a62c471a6"}, key_hash: "sha256:5151e17210402eacc5febc80127d188b0949106be652b2e4f793cbb95cd6941c", last_seen: "2026-12-09"}

	"sha256:5161ef53c3f892310b2acb917a3bf28bdb383cc94640ce84e97e64a3ca8c9fd9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a7b965fedac2750a9aa47733945e1f9e6154162f61eec09654a9d873e4643a79", epstein_exposed: "sha256:7a67adc1dd7d48e9f4c6a69bd9a51250adb54827dfa3a03d26a5f63211bb19f7"}, key_hash: "sha256:5161ef53c3f892310b2acb917a3bf28bdb383cc94640ce84e97e64a3ca8c9fd9", last_seen: "2026-12-09"}

	"sha256:5171e327f1d338a38d1a09e61f1ce0da8ca2ae73868b02645c1b8455dfb45d5f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:4f3b6a6a09f0ab160bafb9fad86e17da7623c3f14090730b8c86c3172d41d192"}, key_hash: "sha256:5171e327f1d338a38d1a09e61f1ce0da8ca2ae73868b02645c1b8455dfb45d5f", last_seen: "2026-12-09"}

	"sha256:517708861b83d245bf3efe15e84a033526cac5b809046d6ac2f87aad837d5434": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9ed32f8eb4042053043e8cfdd8238fae5cd0af099a074f74bb95eb4ef4bd5c99", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:afc18622e43e9b9c3ecb6a9b52fe03be5161ffb618cf9586ca09f1cbcc762cff"}, key_hash: "sha256:517708861b83d245bf3efe15e84a033526cac5b809046d6ac2f87aad837d5434", last_seen: "2026-12-09"}

	"sha256:51804b9dbe1aedb0e31585eeaec660f1507b181f4a1e7e303716a884560a125a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:67ff96b8801ef259320439a5213b6de775a1384d07d636d3f850b4a0ecb5b8c1", epstein_exposed: "sha256:5922351ee7971781287d8673c40638fd3fcad03cf1666827eefb898daac75772"}, key_hash: "sha256:51804b9dbe1aedb0e31585eeaec660f1507b181f4a1e7e303716a884560a125a", last_seen: "2026-12-09"}

	"sha256:51b68c9e10ccdf13b7ff776bb6db55ee9e697a31ffe94eee20ed13f3f46c99a5": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:51b68c9e10ccdf13b7ff776bb6db55ee9e697a31ffe94eee20ed13f3f46c99a5", last_seen: "2026-12-09"}

	"sha256:520354905867f5935dbc0e6e8da443814f82cd547a345f2b1919b8d1b47e5223": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:01ea4c48bc14c31479f3ae5a2a8608a756cb9eaedfa96448e7f4f96dd2dccfc1", epstein_exposed: "sha256:e4bbcf67419316b3760e556e80feea66bbf26245893acbc213e1925c2796bc6e"}, key_hash: "sha256:520354905867f5935dbc0e6e8da443814f82cd547a345f2b1919b8d1b47e5223", last_seen: "2026-12-09"}

	"sha256:52269223eb3e440768ce52f38b417a4616315465da7f5686ac2a85e34672389f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:69484ca2565b188d5b826a5c1b52888556bcfa73fe629ec3dbaa414873a27d02", epstein_exposed: "sha256:b763237cf8a8319e2b1747fd8d1f93560ea0c848091d913bde3dd4e0db58b27b"}, key_hash: "sha256:52269223eb3e440768ce52f38b417a4616315465da7f5686ac2a85e34672389f", last_seen: "2026-12-09"}

	"sha256:5252d8f7c29eb09ca937a93020dbd6f318d639b69372cb988a6776a8cbe0d0c8": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:5252d8f7c29eb09ca937a93020dbd6f318d639b69372cb988a6776a8cbe0d0c8", last_seen: "2026-12-09"}

	"sha256:529a4f97af676120ddda1d2aca282d5590afc1ea122e314fb674e9de68e6d6e4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2425f4f68244f86a1542617fe9d91aace75dd00ea350bc659c83d7fb1edb7a4a", epstein_exposed: "sha256:ad607179e3bec4c81306a717c203c677fdd527afc0b981e0d11989545549d118"}, key_hash: "sha256:529a4f97af676120ddda1d2aca282d5590afc1ea122e314fb674e9de68e6d6e4", last_seen: "2026-12-09"}

	"sha256:52a96c3a70b04fa150f7395129af5123a3b4f13de2e981200abc26172bfec42d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3ff4265cc21fae628efd12ccf21a6b6981089d9976aa83d734833eb48d6c04c0", epstein_exposed: "sha256:334ff8a0d30bdc6d566e9a401eacf1b17344b4d16aeccbdc26bf6af830d3bddc"}, key_hash: "sha256:52a96c3a70b04fa150f7395129af5123a3b4f13de2e981200abc26172bfec42d", last_seen: "2026-12-09"}

	"sha256:52b483fb843862b145f0f2218d30a968a42583453b50e72597b4e575577cd59f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3ff4265cc21fae628efd12ccf21a6b6981089d9976aa83d734833eb48d6c04c0", epstein_exposed: "sha256:4a319cf79c2115e3be1ee3265017933d54b4fdf35a52e387d6c0ccf826dcb5c4"}, key_hash: "sha256:52b483fb843862b145f0f2218d30a968a42583453b50e72597b4e575577cd59f", last_seen: "2026-12-09"}

	"sha256:52d1c79b6b1bc3f672d63fef23f4edd91710064ee212ee9651fd96c7eb352738": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d37ae535340f94e028ef013e84c511c773ef63e86e4063e1b601cd1e42001c0e"}, key_hash: "sha256:52d1c79b6b1bc3f672d63fef23f4edd91710064ee212ee9651fd96c7eb352738", last_seen: "2026-12-09"}

	"sha256:5305abf90cdc2b98748883d9ba082aeeb48245991571f1b09e92107de2631801": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d5cba1cbb1bbc7d20a61760ee97b245a3cb0663c4260f5209c99a4cb05faf1d3"}, key_hash: "sha256:5305abf90cdc2b98748883d9ba082aeeb48245991571f1b09e92107de2631801", last_seen: "2026-12-09"}

	"sha256:5314e26f5e96da6242bd1b7829032f8dfcfce721ac2d3269733434ed3ab1b8ed": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7cfb3889f5011581940c4aad4cee73e2edc74bb973c46f86d7ded98825fe5dcc", epstein_exposed: "sha256:d5b65047412c3344369a8dc8c66a6ac215d58bc2b7a9c1953a4f4a9d94a5a793"}, key_hash: "sha256:5314e26f5e96da6242bd1b7829032f8dfcfce721ac2d3269733434ed3ab1b8ed", last_seen: "2026-12-09"}

	"sha256:53386ce349e37967c69b6ed1014f5a85a525e82706fb37cc602c871930c273e8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:68e8f006c9ac28050b6256f7c5148ac6b397531207c748d2a5d5755d44c925b3", epstein_exposed: "sha256:ba1cc68adf19236a3964f1708ecd12df8efad3c4274e0f46d04b9dacbb0798f5"}, key_hash: "sha256:53386ce349e37967c69b6ed1014f5a85a525e82706fb37cc602c871930c273e8", last_seen: "2026-12-09"}

	"sha256:535750de4e042ab58927d9fb86d0f55079be7deddf9bd341e7df7807dcd130fe": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e2984d194cbeccff7861e69a260053ab237c5ecf7bf38c0d39efa854d88fb21f", epstein_exposed: "sha256:89a2fe9a8ec46a838dad5c2c552c5df9d92e7853da05c430bdb7f8c8cb5e4489"}, key_hash: "sha256:535750de4e042ab58927d9fb86d0f55079be7deddf9bd341e7df7807dcd130fe", last_seen: "2026-12-09"}

	"sha256:53e8e968f9914d83cb9995d05f55636f9999040e83e5088c31435029a6698239": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:36cdf873fcf7dcffef2c2669598ad0a59419c0abcb1f746a83db6122272ce213", epstein_exposed: "sha256:5ce7926867aa2bf51b3c3687edd26178a6828fdba584f658aae9ba17a1dfdb89"}, key_hash: "sha256:53e8e968f9914d83cb9995d05f55636f9999040e83e5088c31435029a6698239", last_seen: "2026-12-09"}

	"sha256:54174ee9c7a929b05ad68374b47fffb46fd9e0dd604164e5ab859a09f49aecc9": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c2c5722a1483abaaa1b1c1e5ad3f4e8c627c8ea08caebd42ae30c27320afed15"}, key_hash: "sha256:54174ee9c7a929b05ad68374b47fffb46fd9e0dd604164e5ab859a09f49aecc9", last_seen: "2026-12-09"}

	"sha256:543955d8865a6e19c9ce0ec8144c6ffe08e4c0378ef6284cabed1b2dac79a255": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a59528d5fb962b7f9cc54038a3f9c9f7e3513c4871e019a5427308e821dc9c7", epstein_exposed: "sha256:4522e59b65f57f84f06c5b5abfb2de8309e5b27a9d584390d062090b119afb3a"}, key_hash: "sha256:543955d8865a6e19c9ce0ec8144c6ffe08e4c0378ef6284cabed1b2dac79a255", last_seen: "2026-12-09"}

	"sha256:547c5a5dec00319504fe6d019fe1c34363a894f9d7a790582d923c2750883be2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7946f65d0abc3f9457b5bfd19ca71cb1c31ee2d21a71892169ead1a1d6585447"}, key_hash: "sha256:547c5a5dec00319504fe6d019fe1c34363a894f9d7a790582d923c2750883be2", last_seen: "2026-12-09"}

	"sha256:54820313d4e30ba518acb34899571b4b70f59a5a98e5191d20a25ce8dcb2e27d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7e34fa9c865416d305e628884f7b0c6f10b33126cc9a42edd99a9a52470fa481"}, key_hash: "sha256:54820313d4e30ba518acb34899571b4b70f59a5a98e5191d20a25ce8dcb2e27d", last_seen: "2026-12-09"}

	"sha256:548e7c5637db89a2fa0934096d2728f0cf89881de1866ba6d878e5f9af87d77a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0103d78ca93c2ee2c4424ee1839dea8f0cbedc0d54d86abd454de99445c864f0", epstein_exposed: "sha256:dfdfb46d637c0bd3adf2390d6d9c167beb6cb8c900adabf6a9bb888033569280"}, key_hash: "sha256:548e7c5637db89a2fa0934096d2728f0cf89881de1866ba6d878e5f9af87d77a", last_seen: "2026-12-09"}

	"sha256:5491205a38d9c377d19e0c5dfc45c3c6eb2d9aa716a96a30a203e815d9ce72a1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:432ed076deb196f2154ee818e5f334124f824983a0b3c62e87705659b8066b8a", epstein_exposed: "sha256:342b6b542efca27880c4ddc0d0bcc8fbc47a564266d6794c033d92c674d4d4a9"}, key_hash: "sha256:5491205a38d9c377d19e0c5dfc45c3c6eb2d9aa716a96a30a203e815d9ce72a1", last_seen: "2026-12-09"}

	"sha256:54ac7a1d9b7586e48c7a875ce0369a4abd7113255b4e367bcd658407a5bc7474": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0e6954340b0425d3b7cb9ee69c37cef8dca5048984ff975e52b5e2aafff4884c", epstein_exposed: "sha256:cdd430b4dd6612d3e8d416e68fcb01eb6cb2a507b758eb1e156fa749fcfb5c12"}, key_hash: "sha256:54ac7a1d9b7586e48c7a875ce0369a4abd7113255b4e367bcd658407a5bc7474", last_seen: "2026-12-09"}

	"sha256:54aed8d3fe47c3675217c848ee4323c5886c3563b39e79b91aba3c0820c09621": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1720ed9499e9f89cee9eff1b6caaaad92e43b88bb833c339f7a17ae5024a6c95", epstein_exposed: "sha256:6014d9e78b38b71fb8dbfbd614f20513aad4d1c643bb05e3786628161ca6199d"}, key_hash: "sha256:54aed8d3fe47c3675217c848ee4323c5886c3563b39e79b91aba3c0820c09621", last_seen: "2026-12-09"}

	"sha256:54c377e6e12989e6f23cbed75a084c94b0fc8ab6c3cb655e0dd8b788aafef437": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c701931b9ba429fdc4813d2938fe128a3a9adac105f3106b8ea424547fa98829", epstein_exposed: "sha256:24a84f20ae6eaea20364cdd90a19fa09c4006e04ed1ec6a4a840155095da7231"}, key_hash: "sha256:54c377e6e12989e6f23cbed75a084c94b0fc8ab6c3cb655e0dd8b788aafef437", last_seen: "2026-12-09"}

	"sha256:54e029d19f8dce37ae4493579eee8401f9cca1d8290f8f1de7fa474e1645ea43": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9759efd2a64c67f0975e53e95f1a48cea006de71c5a30272ee3a55a49781c994", epstein_exposed: "sha256:a2dfc5b5dc2676603ca87ab62a0e9a91736ec0ff450cafbff5d52588a2ac4001"}, key_hash: "sha256:54e029d19f8dce37ae4493579eee8401f9cca1d8290f8f1de7fa474e1645ea43", last_seen: "2026-12-09"}

	"sha256:554a464115a313bef993ccb6f342282dcbbc072d974d51ef243cb08e2a2b3a03": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d9495decd54ad054c827356657180b951923267fc29855475171a4f4e3bf2261"}, key_hash: "sha256:554a464115a313bef993ccb6f342282dcbbc072d974d51ef243cb08e2a2b3a03", last_seen: "2026-12-09"}

	"sha256:55552511d8b91f61a98cfdc73533067ab2e80f5ff073f8b5b188f998a4bc81f1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:549259df7aad536681ba8dd291b82be2ad877479eef1f0ae0715877af80cfa72", epstein_exposed: "sha256:46818c2728b8b4a252a7ac03fc0962f568fab9d31527c9d051b193db22eebd28"}, key_hash: "sha256:55552511d8b91f61a98cfdc73533067ab2e80f5ff073f8b5b188f998a4bc81f1", last_seen: "2026-12-09"}

	"sha256:55c2ea82ea51306d741eeb6d51c6ee3bf8d78e952984c21d5dab86b1254c2dc7": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", "doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:55c2ea82ea51306d741eeb6d51c6ee3bf8d78e952984c21d5dab86b1254c2dc7", last_seen: "2026-12-10"}

	"sha256:55cabd02fea416f0d39fa2ec1c27e0b7ce7a1e4ee4361e1f0f9dc896bcd4ec45": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:363128731715dd28fc468ec91ea1cc65f2ae80d46c17bdfcab4be51aa30a0f4b", epstein_exposed: "sha256:e348e7b1386afa38d1d9cc48f7c74321d8ff50de638193ad1812c2730c421ec8"}, key_hash: "sha256:55cabd02fea416f0d39fa2ec1c27e0b7ce7a1e4ee4361e1f0f9dc896bcd4ec45", last_seen: "2026-12-09"}

	"sha256:55db7ac9b173a4faafabb71b98c34fdf462231aba0fba635d55bedc3e969c4f1": {status: "excluded", reason: "victim_not_self_identified", excluded_class: "victim_not_self_identified", nominated_by: "sweep", extractions: {}, key_hash: "sha256:55db7ac9b173a4faafabb71b98c34fdf462231aba0fba635d55bedc3e969c4f1", last_seen: "2026-12-09"}

	"sha256:55e3d02d727b92c28e2b3a4b536d809c3b5f1a9824b6b4801dcac30bf2d07ba0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:731036085c68a2f380fcda8fb4410d7323307ff2023717c2d0ecb98d1d9c980e", epstein_exposed: "sha256:1c40ddcafa1511ce204400a2bac9cfb43ef8a43647a2cb157e5f437536d7b1f1"}, key_hash: "sha256:55e3d02d727b92c28e2b3a4b536d809c3b5f1a9824b6b4801dcac30bf2d07ba0", last_seen: "2026-12-09"}

	"sha256:55f3dbe69ff3692b69ba601f98460009883616bcc80a5b4f25e602e0f185f2c5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d8d2e67717bdbe09afdcd0ab96016b08d808e1aee22aedc235db7db86dcc03c5", epstein_exposed: "sha256:d5f3d080bf79ccd96205e0e560baf4d63d1785bd93d47b7855198f6a0e5e0c8f"}, key_hash: "sha256:55f3dbe69ff3692b69ba601f98460009883616bcc80a5b4f25e602e0f185f2c5", last_seen: "2026-12-09"}

	"sha256:55f57ee412f208503746ae35f00d6881b41ac4b9e73d0623adccf29344c6f0c8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09728fc51b66e94a4fdb705741ddc95cd7e36beefa55fdccb048a8c9d646a82b", epstein_exposed: "sha256:967b602745b0777b9d7a7c0988b4e6bef8870ff4a8775c447fa7261f21a610e0"}, key_hash: "sha256:55f57ee412f208503746ae35f00d6881b41ac4b9e73d0623adccf29344c6f0c8", last_seen: "2026-12-09"}

	"sha256:5634d0647c7a0c65d6f9f70b2f9a16edba5492c523740a2ac0eed9bc85cc7fe3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0edbe1d6c7929780fcaa00dd2afbdd41e7570f0eae7278ff4fe3a073ae66e867", epstein_exposed: "sha256:04f04588691a8a1a785ca62690b3772cd772a7b5b89de57af46a9f7cfab645f8"}, key_hash: "sha256:5634d0647c7a0c65d6f9f70b2f9a16edba5492c523740a2ac0eed9bc85cc7fe3", last_seen: "2026-12-09"}

	"sha256:563ce6b66142d5e063163322a7077cd6c15fedb8d1bf14f3d62a3e752210677e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:efefc3b93413ac66c97be1d3855a39067f477eb73929f2f626a3df11e981b48a"}, key_hash: "sha256:563ce6b66142d5e063163322a7077cd6c15fedb8d1bf14f3d62a3e752210677e", last_seen: "2026-12-09"}

	"sha256:564eb5ff2ae920cde0c1fd2f404bd3e93f8fb0d2336dddd218925c5e84db65d3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f9287c81209b5a6e50c87df78f6dd13ab34b90d4432577208cc419cfeadab32e"}, key_hash: "sha256:564eb5ff2ae920cde0c1fd2f404bd3e93f8fb0d2336dddd218925c5e84db65d3", last_seen: "2026-12-09"}

	"sha256:56505aeaa9712a22a95260aeb42838c3439e7bfdf5f1cae0082dace1f00e9bfe": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2a907e8772fcd383d008fe0570086d19930ca77bc63dff16c703744e6c0950eb", epstein_exposed: "sha256:b555f2ffc1ffd9bcf0c252b6be8a807c42aebf03ea9a0cca42408d74ecbb853b"}, key_hash: "sha256:56505aeaa9712a22a95260aeb42838c3439e7bfdf5f1cae0082dace1f00e9bfe", last_seen: "2026-12-09"}

	"sha256:567025e361cf4eedaca6ff9c910f3c06ac63510ecb7cf35ce6b3d831d540742a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e8490d5d0ffbea5d60101e0aa11f21a64bad6c2162aec4ab22bb0bd7fbf2e5e7", epstein_exposed: "sha256:4612e5523060923572a6a94a6e816820f0b70771c01e56628583fadcd9305c1e"}, key_hash: "sha256:567025e361cf4eedaca6ff9c910f3c06ac63510ecb7cf35ce6b3d831d540742a", last_seen: "2026-12-09"}

	"sha256:5670a4a0780a8c3c6f387b0d3dba66fdfdc2285468071435711c223645e65a7d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:23ab1cd6d8247c43f8f5ef114b24f0e767e91f6478aac83b155cdfed286eace5", epstein_exposed: "sha256:77e934aab287f8e1bba0d91b6d33485ad862fd638c861aba1e068ccea6fafacb"}, key_hash: "sha256:5670a4a0780a8c3c6f387b0d3dba66fdfdc2285468071435711c223645e65a7d", last_seen: "2026-12-09"}

	"sha256:56905751882e60f914b53769cc98df3fb14f8d93fc32cb735ff3b93d0a52297e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9c07720bdd2a61dc6699e919ce02e79fb4188c186128d9f76fd0e2d8e271f108", epstein_exposed: "sha256:6f5fd414841b7de42d11e560b5d7839f955f7bd84d634f0548875c7a763575df"}, key_hash: "sha256:56905751882e60f914b53769cc98df3fb14f8d93fc32cb735ff3b93d0a52297e", last_seen: "2026-12-09"}

	"sha256:56bb6c027e7a9b6efc753c4e960b58a1e3bc06b9860b9e9c052b947aece2a351": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b5449e74ea9c01303a27261983148013622d08ee750d04ba3a1f38fe5539b81f", epstein_exposed: "sha256:3f75137319630565c62b82ee5654f22e3e63d288715a71b193087969b1b31d12"}, key_hash: "sha256:56bb6c027e7a9b6efc753c4e960b58a1e3bc06b9860b9e9c052b947aece2a351", last_seen: "2026-12-09"}

	"sha256:570390b54fdd0a6726ade0cbc78d2c476ec7d078af28637efefe323e8cb58835": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d1d549259edcb15f4d4b360f6b0ee791e9dc284bdc6c7fd8d3af50ae9f019c2", epstein_exposed: "sha256:d7eaa6c12213f1bb3587146d6db41ff8175f534692c6eeb6c8bfb8d6b552cd9a"}, key_hash: "sha256:570390b54fdd0a6726ade0cbc78d2c476ec7d078af28637efefe323e8cb58835", last_seen: "2026-12-09"}

	"sha256:5719c17395d3d2d4e856632d7da416e0d6765809a09ff848464cf3d7671d90c8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ce82e88b94d1577954f8006c41b4e8f5a1e38eaf4cbc83a872fac46b43e9af9d", epstein_exposed: "sha256:5e5d44f07392906ede3e28f63f35d4e185aee52172e1c37915adacaabac0a153"}, key_hash: "sha256:5719c17395d3d2d4e856632d7da416e0d6765809a09ff848464cf3d7671d90c8", last_seen: "2026-12-09"}

	"sha256:574ffe3a6eb88887ccbae1cf0bdfd99437bbbf0574d4671a743059e0e2a561ac": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:16eb01d24b5dbc9896b707646c0d1e91273b7ac407575ed8c3eeeed30f08e7ea"}, key_hash: "sha256:574ffe3a6eb88887ccbae1cf0bdfd99437bbbf0574d4671a743059e0e2a561ac", last_seen: "2026-12-09"}

	"sha256:5752886ae0226c4499195bf614f886c7c294fce77549437b56e4b350eeb01f56": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d205ad37c902f627e9b90d643c7694f15c7d5a2a4b6b454537f9c58b9d675d3e", epstein_exposed: "sha256:77d3145b1406067ca89fea801c91f37c302482e45b249fa3cdd08b3592a027cb"}, key_hash: "sha256:5752886ae0226c4499195bf614f886c7c294fce77549437b56e4b350eeb01f56", last_seen: "2026-12-09"}

	"sha256:5781f53c23e7a9cdd645093825ddf9c75ea5234f2a288d1de954ccd87d26a5c7": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:45dcd967dcd2dfd599b9db9e3498f056b8f904538ce613153b09d1c08df6e84b"}, key_hash: "sha256:5781f53c23e7a9cdd645093825ddf9c75ea5234f2a288d1de954ccd87d26a5c7", last_seen: "2026-12-10"}

	"sha256:5784c91ef846b6f6cc10d56bc606337cc5d3fab82818291d602cc69e2ecfa65d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:333435a255f08f87fc59e8c4622acd9067aae81ddf2f09c05ac6e42dee331af5"}, key_hash: "sha256:5784c91ef846b6f6cc10d56bc606337cc5d3fab82818291d602cc69e2ecfa65d", last_seen: "2026-12-09"}

	"sha256:5788c44dca6cda2f87cff4ec7470a9f9ef70dcfb5d42958369f9c9245ba0fc00": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:5788c44dca6cda2f87cff4ec7470a9f9ef70dcfb5d42958369f9c9245ba0fc00", last_seen: "2026-12-09"}

	"sha256:57b3ad642f82095fd72f519e7034cf94a1028bf22238c53c907c7b1a7a5ddcaa": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2fd728c6d9548be680ca96b668b2de3b0542ca5e56935dd369b650a928fa45ce"}, key_hash: "sha256:57b3ad642f82095fd72f519e7034cf94a1028bf22238c53c907c7b1a7a5ddcaa", last_seen: "2026-12-09"}

	"sha256:57bf9bfbe70d846a5de6feff9e162690a9f8b3d444b22e9e73db1e6dbcd6ccd3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b60f65ca9734a461cb6920df38096d5bf5ee7ac5aaaca24a5754fd0eba328ed2", epstein_exposed: "sha256:fe91a07480ecf613eb47c8dcb156df2ab0e6110b3b5542720277622aa44ab5e7"}, key_hash: "sha256:57bf9bfbe70d846a5de6feff9e162690a9f8b3d444b22e9e73db1e6dbcd6ccd3", last_seen: "2026-12-09"}

	"sha256:57cea9d9e658f9d825ab3a0e9bd51d47bacfa9a923291708bc93b954b6c279b9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c701931b9ba429fdc4813d2938fe128a3a9adac105f3106b8ea424547fa98829", epstein_exposed: "sha256:3764e9b10e7b4aca90460cf716220d7628e1878b0047ff1af78d7d57d83e24d9"}, key_hash: "sha256:57cea9d9e658f9d825ab3a0e9bd51d47bacfa9a923291708bc93b954b6c279b9", last_seen: "2026-12-09"}

	"sha256:57d60eea308d5f4cd1ac72a2d4757a2d04e6fdd9cb90c0cf3d450ab16846c8e3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7959a055c87236109bb285f84163d91a68ffae3716263d091599a69bfa58f927"}, key_hash: "sha256:57d60eea308d5f4cd1ac72a2d4757a2d04e6fdd9cb90c0cf3d450ab16846c8e3", last_seen: "2026-12-09"}

	"sha256:5851851b546d2bd8635564e16e90557e1e3da8b8b2ef16ea290611a69b452f89": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:3bc80c9a6f5a96745f9edd142b818ad7b4dff53315b0345da0d725333e89d3af"}, key_hash: "sha256:5851851b546d2bd8635564e16e90557e1e3da8b8b2ef16ea290611a69b452f89", last_seen: "2026-12-09"}

	"sha256:5860aeb77758edeff0b01e6320c9efbea2a7b2d07615d323b04cca93661a5d55": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:eb51d0f66ce7b0889b6802245ccb5f6b6ad8c1de022b7e0e7a5af81af8f5dbe7", epstein_exposed: "sha256:274ed31fcc722f9f3990f186df45c936ed42d2eeec12b74f0306bd11a2066ddb"}, key_hash: "sha256:5860aeb77758edeff0b01e6320c9efbea2a7b2d07615d323b04cca93661a5d55", last_seen: "2026-12-09"}

	"sha256:588de447b69a01131f1e8f14dc4498d159d272920122790362397068a13f8a02": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:f6ca284607d03f4832c5f2629ba1b750342d0f5e257885933507a76bd55ac29c"}, key_hash: "sha256:588de447b69a01131f1e8f14dc4498d159d272920122790362397068a13f8a02", last_seen: "2026-12-09"}

	"sha256:58aa0a6800831eb64c54173374246c916745a3b39eda21b0b0193fddc4fbdbf7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1fbbecc8dce1398e8186c6dcbcb5e72f74f8efdf164a2dc6305a968bb2af340b", epstein_exposed: "sha256:ccd7560897a005ccd0dc3c31926622fed86f17fc0bd2e25e477a1a3cbfd90d5b"}, key_hash: "sha256:58aa0a6800831eb64c54173374246c916745a3b39eda21b0b0193fddc4fbdbf7", last_seen: "2026-12-09"}

	"sha256:58df14bf5ba0e2f66565f43b79a7de67d4a038fe6b942089bf81bfe778824b52": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ae19830511037e597b31d7d1c544016f3078d2fad9f246e4df305bd7f37256c5", "doc:house_oversight": "sha256:14dbf162be46c8644538c5daa455c0268fc0651b96ada0dcf262477571d9b00f", epstein_exposed: "sha256:9e52c15ee7c1d836da28d5ac40e3ad6167974b7d1ccb7f4ebd69afea930effa8"}, key_hash: "sha256:58df14bf5ba0e2f66565f43b79a7de67d4a038fe6b942089bf81bfe778824b52", last_seen: "2026-12-09"}

	"sha256:58e281e767a2f0c1476235743994a97cf3521a0c57ce02df1ba3f8cd7894199b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:cdd9d8a02c50778d098a97e03d57638171a4c9a2bae950717f847fb3e962ced4"}, key_hash: "sha256:58e281e767a2f0c1476235743994a97cf3521a0c57ce02df1ba3f8cd7894199b", last_seen: "2026-12-09"}

	"sha256:5917b899e0e0ed6d876c1e5e0177e34b3ee7244c6f384cad0929915ade577f75": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:5917b899e0e0ed6d876c1e5e0177e34b3ee7244c6f384cad0929915ade577f75", last_seen: "2026-12-09"}

	"sha256:592c8b90c3ba61bbfb8262b40cefdbccea9132f1322b7971043cf31421617000": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9b97b22b68ac25f28825f8c2cdee46331a7a7a229a1c1297f5c8f4e371718594", epstein_exposed: "sha256:020c8601af8a3ecd2c418345dae23e676a4b2f49dba8aed5026296bfd19c6c0c"}, key_hash: "sha256:592c8b90c3ba61bbfb8262b40cefdbccea9132f1322b7971043cf31421617000", last_seen: "2026-12-09"}

	"sha256:59448fd57bc75db75b971058217675f3a91fd34d42fed596befc6aa9db48504d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2ceb40ea596f95e892c4e6d52971b177a314afd7fe22237ced5902d4590753f0"}, key_hash: "sha256:59448fd57bc75db75b971058217675f3a91fd34d42fed596befc6aa9db48504d", last_seen: "2026-12-09"}

	"sha256:594cae89e6dd28a9d754e14be086420107417032bc2d62cf3da4ffd66299f4f9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:597b3d98e0eb57c4221690ee690dc5988c60b8186d3c4cf832ed4bd7ba937327", epstein_exposed: "sha256:3ad4f4bb71b64c5f60210e6695143303cf6e0173d6f1b768bdbdfbb1a31fc7de"}, key_hash: "sha256:594cae89e6dd28a9d754e14be086420107417032bc2d62cf3da4ffd66299f4f9", last_seen: "2026-12-09"}

	"sha256:595019011ce76af3e06d87f8a18b8701281995a7289c7222af3171d0e648158c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:95ec1316cc274add65987bc893042eeb2ef95b23ff8626e2413d6b99618acbaa", epstein_exposed: "sha256:c81bab8dad63170d89550861fe762058512d5fa80cc0e6c0df16e1d3b3dd6ea6"}, key_hash: "sha256:595019011ce76af3e06d87f8a18b8701281995a7289c7222af3171d0e648158c", last_seen: "2026-12-09"}

	"sha256:596a1769cdbabbf004ae31385063376afda487e13332f79c187c49fd381df3e4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09728fc51b66e94a4fdb705741ddc95cd7e36beefa55fdccb048a8c9d646a82b", epstein_exposed: "sha256:0a36090e1b1cb8fab3349b5e25e589af06aa84059cd2e442050ed680e9030b27"}, key_hash: "sha256:596a1769cdbabbf004ae31385063376afda487e13332f79c187c49fd381df3e4", last_seen: "2026-12-09"}

	"sha256:59adc639abdc1ae84cc64790ac0c4c1a9c3ff7cbe4cf6a4d85c53a9605953cc7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:41785310f7cdb6d3b6f59c428ed7b1ad82118639d7db9dd7c8d3e0ea1d765b15", epstein_exposed: "sha256:591247b27d39d34149addcdbcae444d98e32b3a11266ea9488b9f8c49862ae1a"}, key_hash: "sha256:59adc639abdc1ae84cc64790ac0c4c1a9c3ff7cbe4cf6a4d85c53a9605953cc7", last_seen: "2026-12-09"}

	"sha256:59cdcbe443b3b6acedb1a7d11b48e159faad59ce63d1fad609eb850ee2bad9e5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:40cc885939fdca1052b71de38d6892ef7a4488b8a4b497cbaedc982192a8d309"}, key_hash: "sha256:59cdcbe443b3b6acedb1a7d11b48e159faad59ce63d1fad609eb850ee2bad9e5", last_seen: "2026-12-09"}

	"sha256:59ea274a434214795f3f44f3fb9f366b6ff673704b9760364373bdbe7ba36849": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:2289387c64bf9076702ba4e48f05feb54210ccbb60ddccd651cabc49201842ce"}, key_hash: "sha256:59ea274a434214795f3f44f3fb9f366b6ff673704b9760364373bdbe7ba36849", last_seen: "2026-12-09"}

	"sha256:5a35188abb03cd56cf51d82f7b776c032b652d25c4b3f8926a855e82b0f088c8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:db7853ed148fdc93a5abb625a9dbb5016e3c25fc189bcb4cb41243d183b931a1", epstein_exposed: "sha256:b7ffae0affe788df612fd6cf69f517afe952296466566c94ad5f93509785cc4a"}, key_hash: "sha256:5a35188abb03cd56cf51d82f7b776c032b652d25c4b3f8926a855e82b0f088c8", last_seen: "2026-12-09"}

	"sha256:5a9a877b4e5f2d29a33263a2154d19541ebc5ab45c897ab67cd71a8aaa762a0c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:29c0c7953a3bb6410a2d9a36083980e1f3328735cd363baf20b580d085a52ba2", epstein_exposed: "sha256:b6366e6a2e6bf25a1c76efa995d1bc04ea4c462a03372ec2b81598d46013e7c7"}, key_hash: "sha256:5a9a877b4e5f2d29a33263a2154d19541ebc5ab45c897ab67cd71a8aaa762a0c", last_seen: "2026-12-09"}

	"sha256:5ac25e98e25ee831e65c2f125f095c46b0cbb350486752466111fecf06aca8f0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6321541200c19f15bca726f3ef6b0dee01d717ec612907c3714b191dcb26da6c", epstein_exposed: "sha256:9e6f6f7b8a9a82b956710ae62dd0748e61455a0fa68667831312679d6e64ce8c"}, key_hash: "sha256:5ac25e98e25ee831e65c2f125f095c46b0cbb350486752466111fecf06aca8f0", last_seen: "2026-12-09"}

	"sha256:5af1c8f722755f05a6ad2ef8fb772673cb77c274c6b2a9adfeec7975aba1f82d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:01ea4c48bc14c31479f3ae5a2a8608a756cb9eaedfa96448e7f4f96dd2dccfc1", epstein_exposed: "sha256:a9d0b45ec182d917d7ae12edb65f212085379844f94729b1b13990acbd529ccb"}, key_hash: "sha256:5af1c8f722755f05a6ad2ef8fb772673cb77c274c6b2a9adfeec7975aba1f82d", last_seen: "2026-12-09"}

	"sha256:5b1ac33abcd918a1c657aca523274288e7fa5976b912055bbfd35e4c88ac9112": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:0d11a1a57e40c574acac178efb8757abf9d317af9de07122b73b130d4965b8af"}, key_hash: "sha256:5b1ac33abcd918a1c657aca523274288e7fa5976b912055bbfd35e4c88ac9112", last_seen: "2026-12-09"}

	"sha256:5b266c114d88fea1d5291fdbb665e305172f62a16eb97acfec6b084f65879f1d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bad53487a7f0ae07694a7c6e36b05bf47d452437e5853606b8e013d4b9f4e4ca", epstein_exposed: "sha256:d0e4f2125ae552de1ca8ce38fef2099aa2767f22e0c595e8e7096d1a921a3822"}, key_hash: "sha256:5b266c114d88fea1d5291fdbb665e305172f62a16eb97acfec6b084f65879f1d", last_seen: "2026-12-09"}

	"sha256:5b2f883dcb666dbacfd7259f77dd55888066f4110519cadcdbe32686fe30c538": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:5b2f883dcb666dbacfd7259f77dd55888066f4110519cadcdbe32686fe30c538", last_seen: "2026-12-09"}

	"sha256:5b82ff03c6e3f117116d044b0e7c0e456b5e1aafb929bf52718d880fbd3bf135": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:63b6c357ef6d91dcbe80b024fb71b84dec05b42d303119b4a39522405d77f460", epstein_exposed: "sha256:d250b83fb8a2883c50507d98b52b9b11b4fceae09f6b25eb484b3bbad5f0127e"}, key_hash: "sha256:5b82ff03c6e3f117116d044b0e7c0e456b5e1aafb929bf52718d880fbd3bf135", last_seen: "2026-12-09"}

	"sha256:5b8cfb0714e8207669816223b57bacf81f84c41453bd4d96d5f5a0ee0a2b286b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a8e209bd82e75fc82e1dc3f1743833561aff6597b8b16fd32a47550ad398d5aa", "doc:house_oversight": "sha256:10a6d6594fa95f6a8fb54507cd47431e2fdc877a98e7d7a438b53a5fb55a1d85", epstein_exposed: "sha256:ba705fe5ba7647a59f659faf2b28a94663d5aa161eb7deea4e786615713d23ca"}, key_hash: "sha256:5b8cfb0714e8207669816223b57bacf81f84c41453bd4d96d5f5a0ee0a2b286b", last_seen: "2026-12-09"}

	"sha256:5c0524e40ef0c6df94026da3a74532ce52de06097ddd4b91565690532c7d90f4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4cce727c428132a442207ec9a7c8567be5dd27356f21c6f832a9b8e8e4b3dcd0", epstein_exposed: "sha256:41fd77796426cc26eadf96b153e7e202694bac874988ee3c1390ee3960b1481e"}, key_hash: "sha256:5c0524e40ef0c6df94026da3a74532ce52de06097ddd4b91565690532c7d90f4", last_seen: "2026-12-09"}

	"sha256:5c1c5abd33536a2730cdf209ef34ff73067216050b82eef5f22172a436976980": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8a33921c88cf1db9061b47ba085750e2d5e9e35c009009b2af7e77e9abf6f604"}, key_hash: "sha256:5c1c5abd33536a2730cdf209ef34ff73067216050b82eef5f22172a436976980", last_seen: "2026-12-09"}

	"sha256:5c2a09913e391ee35ac27f9c20c2b5bf325f717531483a90c63abb1459482156": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c43523bf04919180d2c2b2ce133f41de1f1457a58156c9bfc653acf8dacce06e", epstein_exposed: "sha256:71424b38ae612f19c3daffb64e726153c716d4ebb23bcb106723f8e450c34e7c"}, key_hash: "sha256:5c2a09913e391ee35ac27f9c20c2b5bf325f717531483a90c63abb1459482156", last_seen: "2026-12-09"}

	"sha256:5c594fdc11c2c0bf63b73f7cb0bab25feda43838de6a3a844ceb6adbace07082": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:10b6ad2594c5053be827534df1c90a58bb2bd4586fa8a41cbebbff865b68947c"}, key_hash: "sha256:5c594fdc11c2c0bf63b73f7cb0bab25feda43838de6a3a844ceb6adbace07082", last_seen: "2026-12-09"}

	"sha256:5c59e46362c9af27ed01b60a6b11d9b4a59d519c2f90236c4825ddebcf46b185": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:fe89e09279d62fa340889aca5daa7f47eef26b7cbc5307dba5ca2b651be70a3f"}, key_hash: "sha256:5c59e46362c9af27ed01b60a6b11d9b4a59d519c2f90236c4825ddebcf46b185", last_seen: "2026-12-09"}

	"sha256:5cd6b417e6c1cbb3ba50e17fefeeba78667c564e96c32f322e20093d81b5be1f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f8eb4b2174e7e4f628029c0cc5253b590bfa14e234e712cb64859e94881381b2", epstein_exposed: "sha256:819266274e8c8ef32c6f3134044823f9adf3c5f0a1b744f855fd921d99d46d39"}, key_hash: "sha256:5cd6b417e6c1cbb3ba50e17fefeeba78667c564e96c32f322e20093d81b5be1f", last_seen: "2026-12-09"}

	"sha256:5cea1eca5964baf410f26ea551ea93be7808fd9032e09ec7fb6a2ed7a8a7dde4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7ae427737da8b608c23806eb400782786a1ca2da81b0ea25d150f57bcca6113a", epstein_exposed: "sha256:21b697553de8a6fe17bffb120e160295fe6593b6ad974ff8d6f38aa8e1027f6e"}, key_hash: "sha256:5cea1eca5964baf410f26ea551ea93be7808fd9032e09ec7fb6a2ed7a8a7dde4", last_seen: "2026-12-09"}

	"sha256:5ced2175ff9aff58771e6431172140d69952b311441fb6b39d97f9b8e7e58839": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7552b80944ae381b5cc6cbcf2f975cb7ccb79743fd410d2cbb9c2f4e6abb03dd"}, key_hash: "sha256:5ced2175ff9aff58771e6431172140d69952b311441fb6b39d97f9b8e7e58839", last_seen: "2026-12-09"}

	"sha256:5d21bc416edd148c69356987e3f0aba67aa0de806ab9a98bb4bce2bcf5db21e5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:02e8a21f7f262883922643b600d52213eedc55138d31b41b8872a9b881948b02", epstein_exposed: "sha256:43009bf9664ff11f1c60207160513884c898f251108515e4fbc59aeddb91dcf1"}, key_hash: "sha256:5d21bc416edd148c69356987e3f0aba67aa0de806ab9a98bb4bce2bcf5db21e5", last_seen: "2026-12-09"}

	"sha256:5d4dbc597ab33877375e50c526dc896abd716e1b7b61d381db2c4bfaf7ed4c59": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:16d8a5ae133e6064064f95f4a63743a5347ff0e567fd9fd557e87cab98867853", epstein_exposed: "sha256:89a483cad22fcaeb694a785cc68e1265d8b86551e882351dbe5edab862ce1db6"}, key_hash: "sha256:5d4dbc597ab33877375e50c526dc896abd716e1b7b61d381db2c4bfaf7ed4c59", last_seen: "2026-12-09"}

	"sha256:5d589ac945afd088e3e67a76bb354b2bbeca826f99d288c47102a2d4d5968191": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a8e209bd82e75fc82e1dc3f1743833561aff6597b8b16fd32a47550ad398d5aa", "doc:house_oversight": "sha256:10a6d6594fa95f6a8fb54507cd47431e2fdc877a98e7d7a438b53a5fb55a1d85", epstein_exposed: "sha256:40d719f9d54ffebc886bf9f15321fc9bf400a20ae9dabef4cd785dfd5a27b8e5"}, key_hash: "sha256:5d589ac945afd088e3e67a76bb354b2bbeca826f99d288c47102a2d4d5968191", last_seen: "2026-12-09"}

	"sha256:5d605d83681856119d5f870f275878865e97f4618b11c099c3f6cb9b4a5aa964": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:89f9ae33daff94c965aee3dda22a590abe8c0fdf03cc7fe45c9ef040f3c2f062", epstein_exposed: "sha256:78121fb6dbcc86b1a55fa587e285708d91da5ce4abe72ca91af6488139395bd8"}, key_hash: "sha256:5d605d83681856119d5f870f275878865e97f4618b11c099c3f6cb9b4a5aa964", last_seen: "2026-12-09"}

	"sha256:5d63e1628da5872f16f16f145913ac65b0cf079928e2017d50d712ff1de77c99": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a2dcd752539406dd188d72217ac59dd06c7ba3bfa557350e7f013ae1f95d8f38", epstein_exposed: "sha256:43f1905a19df07bfdb40758ea0c820d682fc35b79c1b3798ccc0ad9ce874ac86"}, key_hash: "sha256:5d63e1628da5872f16f16f145913ac65b0cf079928e2017d50d712ff1de77c99", last_seen: "2026-12-09"}

	"sha256:5dc7957a62e4d7bde0581eeb78852edd112d99ce402edac76fc462a4eb855c55": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9d9c6158f228f63d8e4629dd47fb75e889ce81c8e0e9b0e3bda38bf169bccc64", epstein_exposed: "sha256:23be2e95971fa1e45575bf6a720bbbe958c1f4a5ae84e757905dadb2c88ba415"}, key_hash: "sha256:5dc7957a62e4d7bde0581eeb78852edd112d99ce402edac76fc462a4eb855c55", last_seen: "2026-12-09"}

	"sha256:5e0b0ae3c6ad3c0df33e69e256a2e8a748e04f04abb48d4a568812cc8890ec36": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e264642901ffe5e6337fe81e3e23f5b9207f63bc486160dfc1fc0dea8e591cff", epstein_exposed: "sha256:930c803d4065bf474e37aa6df07719fa7928bcb3bd0b2a6e502b7f21f39aef39"}, key_hash: "sha256:5e0b0ae3c6ad3c0df33e69e256a2e8a748e04f04abb48d4a568812cc8890ec36", last_seen: "2026-12-09"}

	"sha256:5e1d739ac17b63ddb96fbe4b08077f7f46b4bb350e1a5191750a34076e9be256": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e2ddc840891b1bed279620b29b50462f1d0459981e4a744bcfd95bde07e3dc42", epstein_exposed: "sha256:c7eb2f2ddeb8615ea2378ff786ea5b8199157f4b95eb7de8c3672f1699277fc6"}, key_hash: "sha256:5e1d739ac17b63ddb96fbe4b08077f7f46b4bb350e1a5191750a34076e9be256", last_seen: "2026-12-09"}

	"sha256:5e574533f3a3de40ac2a9364af85029a19effe460af98a458c0707544d6182bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e62b75136a374e22ebfd16f130954a9ee726278603e254eced60f58fc02561d1", epstein_exposed: "sha256:cc49e492ca5fc97e8b3dd275e519b6e96a60b045f07741603ba2f4f852f8c7d8"}, key_hash: "sha256:5e574533f3a3de40ac2a9364af85029a19effe460af98a458c0707544d6182bf", last_seen: "2026-12-09"}

	"sha256:5e5c8d3f2690f5057a7585367f2e37ef3e1844e92f56751cc9857e5f9372df7b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5e22168f09aa60a7194ea729c5b512931925b726176469b8afb1d0a72d0c71a1"}, key_hash: "sha256:5e5c8d3f2690f5057a7585367f2e37ef3e1844e92f56751cc9857e5f9372df7b", last_seen: "2026-12-09"}

	"sha256:5e686ff6397063e8a99f72368463f2a884c2cee20f7a2a17e5d89224312adc33": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8fd984c6f0a6682434d90e8a7f61325e475bbfdc4a3f2429131c05d19902e558", epstein_exposed: "sha256:bd3b389ec9ff5ca6fd51a98043f22ac5260e57e5604aa1e47832dfca3953216c"}, key_hash: "sha256:5e686ff6397063e8a99f72368463f2a884c2cee20f7a2a17e5d89224312adc33", last_seen: "2026-12-09"}

	"sha256:5e7bfde7b9600b6ffb29be0e3109bfbbceb999f32f94f4be55c9784667e3559c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:486761eb9b56d55cfb178ed309b19475a1fd5c6c04d91bd86c223102640fd3d2", epstein_exposed: "sha256:514cb6ff0a2d0b18fe9b1f7adeb14d37edf9d5cf9a362a516adaa3b53bfdb87b"}, key_hash: "sha256:5e7bfde7b9600b6ffb29be0e3109bfbbceb999f32f94f4be55c9784667e3559c", last_seen: "2026-12-09"}

	"sha256:5e8bbe705741e9b1d23f14c1a803f8eccf3facf7d36d1e72f881c8fcc84e941b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:589bfc520b831e4e5f899d424fdd1902a43d42411b93e266b9aa72d11ec8fe0f", epstein_exposed: "sha256:f86aefd69973c1cd0fa975a55668b4f940eef879b81379922b75cd868ea9781c"}, key_hash: "sha256:5e8bbe705741e9b1d23f14c1a803f8eccf3facf7d36d1e72f881c8fcc84e941b", last_seen: "2026-12-09"}

	"sha256:5ed74d3697443ea9c9af28c83ea4d055faccc8db873fec0c26e83615a0807367": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d9a600e52758e457d9d7bf188657ea6615196c1b56ee34c81d69ac7a711c833a"}, key_hash: "sha256:5ed74d3697443ea9c9af28c83ea4d055faccc8db873fec0c26e83615a0807367", last_seen: "2026-12-09"}

	"sha256:5ef8b280bf4400296e67de1fb72185cd53156c230482eefd2feefd25a6ee9a36": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dfde942f124cc3988a770ea26db6a15230eda93e988f9c83487fc75e788b1a9a", epstein_exposed: "sha256:ed1b9adb7614fbc0baed6407f160f3b91dd4da8a366c603f2fe4ad4e09864e91"}, key_hash: "sha256:5ef8b280bf4400296e67de1fb72185cd53156c230482eefd2feefd25a6ee9a36", last_seen: "2026-12-09"}

	"sha256:5f40d1de4a9847485e3927f60a7476f522976e6a880e150493a28d7334657531": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a59528d5fb962b7f9cc54038a3f9c9f7e3513c4871e019a5427308e821dc9c7", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:e35fa1a5eb3fdc36166f75a1f3fdcb70a37aa1fb6ec91f905a098f70095ddaaa"}, key_hash: "sha256:5f40d1de4a9847485e3927f60a7476f522976e6a880e150493a28d7334657531", last_seen: "2026-12-09"}

	"sha256:5f7d1cc1de697b184c2b829f4dd41b4c0dd7cc11b9099ec0b7eaf0e14194be48": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c98aeb5adfa3cb76c62ace945022e179e703b110fff0641eed8fd90c81e1c9b6", epstein_exposed: "sha256:0b6ee8a7deee752f5ef4e2fa5ebd385b08d1ad67d432ce21ec957a0a4e25d03d"}, key_hash: "sha256:5f7d1cc1de697b184c2b829f4dd41b4c0dd7cc11b9099ec0b7eaf0e14194be48", last_seen: "2026-12-09"}

	"sha256:5fd09bd238e965c3d9640aedb4ebf341f7e41c396bea8d87fda5056cae841b7d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dd37b2e693a54bfabc6c1d24d4f2b4ae75415b55472a132ec12db8d139c92d69", epstein_exposed: "sha256:d0980d04c0b7ac01406cb8b42cfe1d5b2585db2aed9994483c03a85c8c6d28dc"}, key_hash: "sha256:5fd09bd238e965c3d9640aedb4ebf341f7e41c396bea8d87fda5056cae841b7d", last_seen: "2026-12-09"}

	"sha256:5febb9895ba2b214e7ee0b8938d4b662f445752dcf8ee801bb0ad1c3859ecfca": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:fa779407ff013183acac9844f18d58847a6231956bdef8d24441f237699d77cb"}, key_hash: "sha256:5febb9895ba2b214e7ee0b8938d4b662f445752dcf8ee801bb0ad1c3859ecfca", last_seen: "2026-12-09"}

	"sha256:5ffefa96029b3972a953f300b06032ff4689c057b3ccc2258d244d99be5f8abf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1ff8d7eba59528e90493e1fbf6f032f86bc41726fe8463b904ff6e781da09f4e", epstein_exposed: "sha256:b7c02db017bbff9429c0a41b80d99cc18525fe5b9ac555e10a317da51d4de3d7"}, key_hash: "sha256:5ffefa96029b3972a953f300b06032ff4689c057b3ccc2258d244d99be5f8abf", last_seen: "2026-12-09"}

	"sha256:6011764716d5cc9552de3f25d1367abdebe979504d9a2ff798f7bdf899341980": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:24470c95b0f425ba986f5695d84d1739603dea028af9c7560fce58e252fac153"}, key_hash: "sha256:6011764716d5cc9552de3f25d1367abdebe979504d9a2ff798f7bdf899341980", last_seen: "2026-12-10"}

	"sha256:6046a031ec97b9d5c76d4f62088e2678d5f126ba413fb8727f8604524580eb4b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4460158597cb07ff28fbfe1d369c42f949d6d8c6296852be0757f83dae4745d7"}, key_hash: "sha256:6046a031ec97b9d5c76d4f62088e2678d5f126ba413fb8727f8604524580eb4b", last_seen: "2026-12-09"}

	"sha256:608d4c1500b24cb2c677139b2c257dede273b251b4c21f0c33c3dde1f3841b78": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e35a0ee1b94b23cd7d1313c574db8f49a6fc2b4dfe6781412dcde66b28178d62", epstein_exposed: "sha256:4cdbc98698b67c1f9340a877845ac3db42d56bc6a12bda73dab851da9740d359"}, key_hash: "sha256:608d4c1500b24cb2c677139b2c257dede273b251b4c21f0c33c3dde1f3841b78", last_seen: "2026-12-09"}

	"sha256:609cba361c2e6d9c08fe66f1393e80312cd1d8edfb9dcaa737c63c23784058bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:042eaa03cfd59889e1b4ed2999cb836dd3e8982a130a1a5e73e307c13c53380e"}, key_hash: "sha256:609cba361c2e6d9c08fe66f1393e80312cd1d8edfb9dcaa737c63c23784058bf", last_seen: "2026-12-09"}

	"sha256:60c364235fae07b7dbd3034b50f7b42f42a0072c66ba36bf92bf1ef5c502ea7c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8d721144c7e41fe0e35d0a2a07d47675032984c53735930a1902d219397644db", epstein_exposed: "sha256:68bd3d5b22329453855bf06cd776e4723c8ae737810bff5f3165db09fb2c8ee3"}, key_hash: "sha256:60c364235fae07b7dbd3034b50f7b42f42a0072c66ba36bf92bf1ef5c502ea7c", last_seen: "2026-12-09"}

	"sha256:60f5683de3878c1431ed52f78c3903d516b649f8d0b8645907f7308b92c874af": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ccbb8325e4aeddbdcbd796ef31a06cccda5dc8c8c57780e11d4396f856dbe2bd", epstein_exposed: "sha256:2c2867471e325f0b14f95c59f183fc05c1ef8c8aab55e5b96599a0288f3bb916"}, key_hash: "sha256:60f5683de3878c1431ed52f78c3903d516b649f8d0b8645907f7308b92c874af", last_seen: "2026-12-09"}

	"sha256:6135797508cc34ad4384dbed190827dc2b5e8dbbb2df6bdd9d7327f5d699f00c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0480742189c35144595e2e481246b29c98cf04645b291a03351b68aba6024179", epstein_exposed: "sha256:eebebf2cbbb7410c0566ea814ad8fa694b4d7ddd26773b7774166ccc88c4e0cc"}, key_hash: "sha256:6135797508cc34ad4384dbed190827dc2b5e8dbbb2df6bdd9d7327f5d699f00c", last_seen: "2026-12-09"}

	"sha256:613862d3037a93edea36ca6a26af87f5383b87560ed1844f71582fdc7db5746f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b7d02de4a9c8cf9207fd26616951e89ca2bf1bc65f94f940c45d0854d73913b5"}, key_hash: "sha256:613862d3037a93edea36ca6a26af87f5383b87560ed1844f71582fdc7db5746f", last_seen: "2026-12-09"}

	"sha256:6186dd1c32bb371539d5b5fa865835b5d6aac63c39f4994c1a3c58694305d915": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:daec5fc9ae226fe80991523b95b09ff7b0477aa0139c83c6cec3832d57da7895", epstein_exposed: "sha256:eb06c9ac7b0514da69b44f92459d5389b1604053b8e82580ca40154bdc354399"}, key_hash: "sha256:6186dd1c32bb371539d5b5fa865835b5d6aac63c39f4994c1a3c58694305d915", last_seen: "2026-12-09"}

	"sha256:61a561658e4b90b0fd2b49a16a3ea3d9ef713644b5f661cef693bf90561f2867": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b479be3b235eedd3e38dbf5572d0ed0ca613184938eae286b6104d2dc6afe741"}, key_hash: "sha256:61a561658e4b90b0fd2b49a16a3ea3d9ef713644b5f661cef693bf90561f2867", last_seen: "2026-12-09"}

	"sha256:61a906acea58f864ce73a81c052dda4d1be66d35e68e26dab61666fa8a6415f1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5b9734f9738a0f4ce7306a8ba58ab2d521ab14d8e0936692b68b03cc5cc92f87", "doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec", epstein_exposed: "sha256:e2ec84ffc88ee515302a4a14aef2c80782a1659cba106b05eb2ddd7cd7fb39d3"}, key_hash: "sha256:61a906acea58f864ce73a81c052dda4d1be66d35e68e26dab61666fa8a6415f1", last_seen: "2026-12-09"}

	"sha256:61e0815d95cce00d7c0b9781ac683c3c27e641a255b9526fe59e8e507a289ac6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0277d8c9d1fdb3e8d7144ced08b3913e75873e90360c32b96efd1d1c6e7e7724", epstein_exposed: "sha256:f0107bd833a64c55c6af7ba29574276a3d96b04cffbbb55eaba3ae3a64a2fa80"}, key_hash: "sha256:61e0815d95cce00d7c0b9781ac683c3c27e641a255b9526fe59e8e507a289ac6", last_seen: "2026-12-09"}

	"sha256:61f4747073dc1793125b5ba5dfa1ab558f702ebc7d4711220c9f7907c8791c81": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:267d92e55444370c7476026519540c49e96379528334f35283126d66ec12353f", epstein_exposed: "sha256:5d21ced4256a69b0fadcc2a283f899fc25998283270b0b97026da396f3fc33e4"}, key_hash: "sha256:61f4747073dc1793125b5ba5dfa1ab558f702ebc7d4711220c9f7907c8791c81", last_seen: "2026-12-09"}

	"sha256:61fe58b8af2bbf5f31492f18719ffa01bc81ca97d0b2d499321ecf9fb8f243ca": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:32892a5c6cb026e1e417ac6ca79033cdc5e662a1d2b93765aecbb13c915e419b", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:65a1fe1fec6693ed743bdcbbdfcc2df3bf1e77b51f0176623cf112e9795df8cd"}, key_hash: "sha256:61fe58b8af2bbf5f31492f18719ffa01bc81ca97d0b2d499321ecf9fb8f243ca", last_seen: "2026-12-09"}

	"sha256:6204162603530d667532a3ee22b4f55b78ee2e8db8b079550b0438189c375696": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d5184e3204a663623485f2277eb5e1cbada0884537a9244106619df2e9061fc8", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:3b106ec3362990c2662b98b43e51105f7ea161647b0425d677432b5feadabe93"}, key_hash: "sha256:6204162603530d667532a3ee22b4f55b78ee2e8db8b079550b0438189c375696", last_seen: "2026-12-09"}

	"sha256:621cfbbcfaf9d8df27177cdd0ee65ad45ffc02f0b7efb38dbf2f33b4426c0ee8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:84a36d24a5fbf52b25c33ab916ef9a3f1ec9022e0bd9fa5f27d7af84342ea7f9"}, key_hash: "sha256:621cfbbcfaf9d8df27177cdd0ee65ad45ffc02f0b7efb38dbf2f33b4426c0ee8", last_seen: "2026-12-09"}

	"sha256:6260c6ef8bad0230e4fbc8ba2a6973b8002d9c0c29ac764b98af2ae6ad776120": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:0cc40c36405845ab800e7567880623c7e42a143dda143aedd1f20d71ea0a69e7"}, key_hash: "sha256:6260c6ef8bad0230e4fbc8ba2a6973b8002d9c0c29ac764b98af2ae6ad776120", last_seen: "2026-12-09"}

	"sha256:627f457295e86cff2471b3124cde0fbfee6cd1b88acd40a4c08d0c39b68cdf36": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c24368ebf33afdda4ebcd578ad856a660c6142499049031d37101f83e8963709", epstein_exposed: "sha256:e211c301a59f2f38b2b50cf12487b061a44b8bbe63bb1f9e06a991a8cc4fe4cb"}, key_hash: "sha256:627f457295e86cff2471b3124cde0fbfee6cd1b88acd40a4c08d0c39b68cdf36", last_seen: "2026-12-09"}

	"sha256:62b204bff5537cc634ab16c843ac974ce039ec1eb18ba17835067ed6dcfadc3d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:85e2402fc288ab805537abae2b2e210bf0e4c1b0bd666c11fdcd1677f3f68ba6", epstein_exposed: "sha256:00bc00c9252d4aa6d0d29d866bd8260df7d2dcfe1f677bf975b6f65451a53a4e"}, key_hash: "sha256:62b204bff5537cc634ab16c843ac974ce039ec1eb18ba17835067ed6dcfadc3d", last_seen: "2026-12-09"}

	"sha256:62b3fc2edaa1788d4e7ffa36533fe7532bf5bb17af5d9d0af23f5317b1336192": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8d2d56c185cfcbbf11a80b2a84787d780889929eccd752a39874f53454628605", epstein_exposed: "sha256:f554f2a6bdb65abeb3a922c75061ad3205d46f6a9451f5b1a91fc7e6cdbaf62a"}, key_hash: "sha256:62b3fc2edaa1788d4e7ffa36533fe7532bf5bb17af5d9d0af23f5317b1336192", last_seen: "2026-12-09"}

	"sha256:62bc579606ed9eda3d67fc00a81354f1d0eda6730e99834c57dcdc78bfb9d1dc": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3ec39e9240107d13554ced4e050a99a47bfd02d82de7c829b4f5e6fae9d73677"}, key_hash: "sha256:62bc579606ed9eda3d67fc00a81354f1d0eda6730e99834c57dcdc78bfb9d1dc", last_seen: "2026-12-09"}

	"sha256:62f80466c24e7ba2af8310333c3856686c518bedd9d1a23adb95325b33a36467": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:292033dce6d58b42486c78b7203b0bf554e229767c9ed80a5bfb754b3ef50b70"}, key_hash: "sha256:62f80466c24e7ba2af8310333c3856686c518bedd9d1a23adb95325b33a36467", last_seen: "2026-12-09"}

	"sha256:63089b71ae381e2b30b929f457cbaff739f94d2a31ec303b090f9fa39d21a6ab": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:02d47c6c773543a8b9016cae907dbe75a16c5f31f35ed48d35b55315ed3bf291"}, key_hash: "sha256:63089b71ae381e2b30b929f457cbaff739f94d2a31ec303b090f9fa39d21a6ab", last_seen: "2026-12-09"}

	"sha256:63258b21d2daafc9c39ea5e003adbc69c2d3c9f97c9e4f040d47f505c6c55beb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4120f352bcf1deb117c4ad67d30fd551dc5e1ec7b88be40ad88bd2999a2ef9e5", epstein_exposed: "sha256:8564dfe18a03eedf4fb7e28f3b0d2a698a89873bc40b770812c5485ef22d6d39"}, key_hash: "sha256:63258b21d2daafc9c39ea5e003adbc69c2d3c9f97c9e4f040d47f505c6c55beb", last_seen: "2026-12-09"}

	"sha256:632d98fcd503ea0a5e3b5cd1efa4e21848c52a08990bad12133493f3938ceb77": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:785524ec3db4d5c29fc0e8cb6e47d25715f58b771e688e6837bd5f79a6f0c116", epstein_exposed: "sha256:fad219cc41694b60ad46018e20e2dba94029b37c4a9ad096dea3e6542ed8cb4b"}, key_hash: "sha256:632d98fcd503ea0a5e3b5cd1efa4e21848c52a08990bad12133493f3938ceb77", last_seen: "2026-12-09"}

	"sha256:63372c66e2cda06c414f7963793ea7da967f911280cf1b6938b74a038815eee1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3877c4038b30daf0fb18d8d726757a25898b8e44324d6fde4a73b6500b48b535", epstein_exposed: "sha256:3d52b0e755d052f54b5c182ace528a84ad6cd9199a9f002cf2862741e283de41"}, key_hash: "sha256:63372c66e2cda06c414f7963793ea7da967f911280cf1b6938b74a038815eee1", last_seen: "2026-12-09"}

	"sha256:6342ffabfe704cd8a7e23025ee332512a5646c4a972d085d6ea7a2b2504cd252": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f8e07353e85c3496e3424e628189d5ba3f4392b050e20afec6f438d83cab561b", epstein_exposed: "sha256:11e0ea5a95a9dfe5624d3a74da9bcff00b4032ef18d7562fdeadef09c36c38aa"}, key_hash: "sha256:6342ffabfe704cd8a7e23025ee332512a5646c4a972d085d6ea7a2b2504cd252", last_seen: "2026-12-09"}

	"sha256:637d4d534ead18583d992d081b65a17e47498b0148f9e7405985084e1769344e": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:24470c95b0f425ba986f5695d84d1739603dea028af9c7560fce58e252fac153"}, key_hash: "sha256:637d4d534ead18583d992d081b65a17e47498b0148f9e7405985084e1769344e", last_seen: "2026-12-10"}

	"sha256:63c16384a6793323e6b737a057165242b536d868ab5b43490181ef319c702706": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c747638f49fa117dc6d2ce1aaecd567c2ad5dcfa4a317435b2fc1105f948bb3b"}, key_hash: "sha256:63c16384a6793323e6b737a057165242b536d868ab5b43490181ef319c702706", last_seen: "2026-12-09"}

	"sha256:63c8d8126311467e4ba451c189a0dd32f553a59a78184f4d48f83384ca375189": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:95ec1316cc274add65987bc893042eeb2ef95b23ff8626e2413d6b99618acbaa", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:6583cd33a84a663feb3880eecddabf0c9edf46aba61904558514621f125383b3"}, key_hash: "sha256:63c8d8126311467e4ba451c189a0dd32f553a59a78184f4d48f83384ca375189", last_seen: "2026-12-09"}

	"sha256:63e0e08596fbdf7dc8cfe9725acd7e1f210d3666ecc180fcca44151940e01239": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:786ea42cf7c807a2b851027cafe566902de4db2a24fec0b33fe52e386a3e67de", epstein_exposed: "sha256:3115740f3e00c3bc35705466a86fd5f6b796fc4c4a414c4e0d795112eb6039a6"}, key_hash: "sha256:63e0e08596fbdf7dc8cfe9725acd7e1f210d3666ecc180fcca44151940e01239", last_seen: "2026-12-09"}

	"sha256:63f5d31bc5e65063a6714c8043458ee2caec66d6c51bf2a1695047a4b08b60f3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:da8677825e9df0b4dd347df236cd68971de8a42983282d4957090fed914591b3"}, key_hash: "sha256:63f5d31bc5e65063a6714c8043458ee2caec66d6c51bf2a1695047a4b08b60f3", last_seen: "2026-12-09"}

	"sha256:64145d57e3713a205626d64e7e4942a11c30914137dab33930f66f9570c8f482": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:83081474ca26f899482238f026d4aae02baeca3cbc259780df172b32b10929ab", epstein_exposed: "sha256:2a61b8c26686245143b167d26704bd43bc25bfed4dfad8dd22ae48ea9af021a7"}, key_hash: "sha256:64145d57e3713a205626d64e7e4942a11c30914137dab33930f66f9570c8f482", last_seen: "2026-12-09"}

	"sha256:64517f14efad4daf54173a8305a5da076b5a8da4e9e935817e35041349ec2ab5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ed8c8470b1dd8f5cd7fc67cd7acff29433d2f6c5036105d475a1beda20cb22be", epstein_exposed: "sha256:e54f284d408830897647209f416a9c910ed52aa53b512ed6048061949b918b41"}, key_hash: "sha256:64517f14efad4daf54173a8305a5da076b5a8da4e9e935817e35041349ec2ab5", last_seen: "2026-12-09"}

	"sha256:648cdaec9010cfc7059cc0e2245d11e903b975b8d8df3c23f47fc92e1f469ba4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9d686059b5784465e6e233b5448ce6b80391887747ab8838e5372fde9174cebd", epstein_exposed: "sha256:64b46cddc816fd77c2fa39080ecda074f644c56e0e5884722a797cc1322b2f35"}, key_hash: "sha256:648cdaec9010cfc7059cc0e2245d11e903b975b8d8df3c23f47fc92e1f469ba4", last_seen: "2026-12-09"}

	"sha256:64ad2ab7ebace277fe755a990b743634a1fc9fa87ddbe1bf08b61f093e1f643f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9ad1dd8baa6c5ef18644aa288022b8a05da1e6e0ff9a569064c0d49a363aa846"}, key_hash: "sha256:64ad2ab7ebace277fe755a990b743634a1fc9fa87ddbe1bf08b61f093e1f643f", last_seen: "2026-12-09"}

	"sha256:64f000f7550792c96adad839119abc3bbeef1b938bc2d128e93948928591dabc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:471387cb466c273f2a1837cf92082d1d2c4dc13967a4d4647bf7ddb56ab68340", epstein_exposed: "sha256:de4a763154748aef41908606a66d1ddbcd5d5e3423d9112f2364f1c53403694e"}, key_hash: "sha256:64f000f7550792c96adad839119abc3bbeef1b938bc2d128e93948928591dabc", last_seen: "2026-12-09"}

	"sha256:64f2875f56d6c4953396f7bb51268130d42ea5eb8a5ca27b9ba0ab862900d763": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:45dcd967dcd2dfd599b9db9e3498f056b8f904538ce613153b09d1c08df6e84b"}, key_hash: "sha256:64f2875f56d6c4953396f7bb51268130d42ea5eb8a5ca27b9ba0ab862900d763", last_seen: "2026-12-10"}

	"sha256:650ce7994ff0fa96063b42005a084855625ed2aa5169518da0e539fcfd70d336": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2f7572d6dd86318593978be575568a02605431bd79b42befc5f1aea13e392bed", epstein_exposed: "sha256:53cfb70e740d610b7c7be00489d5adf5b6b720714ab434555099b25a72db5e5f"}, key_hash: "sha256:650ce7994ff0fa96063b42005a084855625ed2aa5169518da0e539fcfd70d336", last_seen: "2026-12-09"}

	"sha256:651ede505071d01a59f80a26b49636f5ed1108a745503e2bb2454dbb8c1e3319": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8dcc5901ba735cf638c0931ad232f1511b856bc585ba33f6b19868a0b379d933", epstein_exposed: "sha256:f07c25368ff5b517e18371692b4a1a222a476262076571f72ac46aa3f123bf75"}, key_hash: "sha256:651ede505071d01a59f80a26b49636f5ed1108a745503e2bb2454dbb8c1e3319", last_seen: "2026-12-09"}

	"sha256:654a55af7bf0e953e0ed6d820d423d041867df89ccd096614037c17d7a799a32": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:34d5185a5718775fb5330776d03565cff98cc687a8905e6f33972fcf7fc52bae"}, key_hash: "sha256:654a55af7bf0e953e0ed6d820d423d041867df89ccd096614037c17d7a799a32", last_seen: "2026-12-09"}

	"sha256:6569dafdd8535654503e00a18c73f2deac094689bf5aeead1e29f3eefd439545": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:4599bb3cdbaac61d1894793323fbd539ddfcde99c7c1b0bd6eb1c6009b3f0500"}, key_hash: "sha256:6569dafdd8535654503e00a18c73f2deac094689bf5aeead1e29f3eefd439545", last_seen: "2026-12-09"}

	"sha256:65b41b6cef27a3a05be94f4476ff932367e205abf3a97fd10be85914418fb7a1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3803be49ce9db236efecec0d071eb9a820323c02125bd3d3314ebcc3e69769ed", epstein_exposed: "sha256:d49a32a0555df007483599daa945ec8db060123d3b3a42034423528c3bc65165"}, key_hash: "sha256:65b41b6cef27a3a05be94f4476ff932367e205abf3a97fd10be85914418fb7a1", last_seen: "2026-12-09"}

	"sha256:65d95d9b40819d7527c4564004be1ae072c6a8ae80d2a532be7a1e77b2be58b2": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:65d95d9b40819d7527c4564004be1ae072c6a8ae80d2a532be7a1e77b2be58b2", last_seen: "2026-12-09"}

	"sha256:65ea012bf7f74ec34d44d96d3cef124a5d0a3c53db4737f7a9ace0613ff4264c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59c90b96a3d73f125df00881aa544c1f2c5975e6785eaa1815ba8bee1223ab6e"}, key_hash: "sha256:65ea012bf7f74ec34d44d96d3cef124a5d0a3c53db4737f7a9ace0613ff4264c", last_seen: "2026-12-09"}

	"sha256:660527526c0232ee448e5e8c9ea12a326fd1dc1e4bfef350fa31609ae25794db": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:785b4826be0f4928b5e8580f99e3f5cd51be0ce399cee5ca47a1f479672c88ff", epstein_exposed: "sha256:f7ea1e5f1e6d6a51463a320f4aeb080769a3fd1dee6b0eeaca5427bf9d223323"}, key_hash: "sha256:660527526c0232ee448e5e8c9ea12a326fd1dc1e4bfef350fa31609ae25794db", last_seen: "2026-12-09"}

	"sha256:660be69ae252830e74770dcb77795dcbabfec2288862915757bc10207f4583bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:555fc349cc2ef78deb421bd0722c8d31c5e2342613c5904b8018c7dd2508a126", epstein_exposed: "sha256:19a63935335865bf0529882bf1b2c8d547038cd9a247c61f96957ad485c6b6a8"}, key_hash: "sha256:660be69ae252830e74770dcb77795dcbabfec2288862915757bc10207f4583bf", last_seen: "2026-12-09"}

	"sha256:66124f7d5b6d74c8f9d2d1e7870d87d802854e353013eb7888e5a61f30bac86a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aca6f85dc39f47574a91715f25b13372985e960ac008c821b5c624b2eca87fce", "doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec", epstein_exposed: "sha256:9e5e87108f7e32652f06371e1fb451b83df8dd3b3f930c176f5818284124cda5"}, key_hash: "sha256:66124f7d5b6d74c8f9d2d1e7870d87d802854e353013eb7888e5a61f30bac86a", last_seen: "2026-12-09"}

	"sha256:661bebe8506c4af154839085672a4594bca32a185b89bb5089721a37e3bc875f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ad277bdf73f4a100676aede131a9f3dad409edd6db30b95563be9b5f64195e75"}, key_hash: "sha256:661bebe8506c4af154839085672a4594bca32a185b89bb5089721a37e3bc875f", last_seen: "2026-12-09"}

	"sha256:66300085f46e85149036b392f1fb08cac3eb8eddc4d5da6ba42448842a87faf5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6e653c2c6f60c8aafdd485b10b21b6417a3e4e4b1725c28afcbc3f55549f3a3c", epstein_exposed: "sha256:a9abf3c5eb3a22da0e81e1e0641cdfcb43d54a3a37a44b92c1e3f88754ebb905"}, key_hash: "sha256:66300085f46e85149036b392f1fb08cac3eb8eddc4d5da6ba42448842a87faf5", last_seen: "2026-12-09"}

	"sha256:663e11a0041f61c0fb89da0988d6dcc5ddf3eadfb0d72b3d04efa38b979ccbb2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:823e7d31f63ec5af223f2a8e942dd43a35c27a3f633bf8aceb52803a56e3476d", epstein_exposed: "sha256:916acaf633fe020f5e0cc9389cc0327ebcea9ab626c7f50f527dc16c58c932bc"}, key_hash: "sha256:663e11a0041f61c0fb89da0988d6dcc5ddf3eadfb0d72b3d04efa38b979ccbb2", last_seen: "2026-12-09"}

	"sha256:667d94d72d9c90ff0463df9bf4c12b893867adaf0d14f56242963b4f0317d867": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d3600ef956f88d7f55aef684dd200b98fc1031d1617245dcf4278090fd8d4c0e", epstein_exposed: "sha256:334ffe5787b64c35c902b7b37b36364d4b37220e0ecbd7661ae232672ff220ad"}, key_hash: "sha256:667d94d72d9c90ff0463df9bf4c12b893867adaf0d14f56242963b4f0317d867", last_seen: "2026-12-09"}

	"sha256:6694dc3948f61001e6da338a5a0f6293f0aad95568a1cd8672a930a4bb5534a8": {status: "rejected", reason: "spelling variant of jack_goldberger", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e20bfe8a7dfa664df400a1d195d4ddf9704c104dc1d35bd4b1bd3255b17a8c2a"}, key_hash: "sha256:6694dc3948f61001e6da338a5a0f6293f0aad95568a1cd8672a930a4bb5534a8", possible_duplicate_of: "sha256:83a2c718937d9da75abd4d42d72dac37a96e0ac5d52a74cd87d4a3edc70842a5", last_seen: "2026-12-09"}

	"sha256:669b28f288ab0ca02db45ad5380a6b5e9b8b30c82bef00d014bda5f306510dec": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8f8bcbe49e8c5e69293800ba02dca45e1438989ba256a4d060410f5c0136c82c", epstein_exposed: "sha256:a67f4b431f1d8a9e500b8fd117df64b38bb33f37bf9b1f35117049dd265d593b"}, key_hash: "sha256:669b28f288ab0ca02db45ad5380a6b5e9b8b30c82bef00d014bda5f306510dec", last_seen: "2026-12-09"}

	"sha256:66c8df94e449efce76a73a26b5d87314b8a2589c8720774112382be13c8738ba": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:dce8332d1a269298c2b5b8aed6ce11ffcded7995ef2c4ca32a3bf13de8a46c7b"}, key_hash: "sha256:66c8df94e449efce76a73a26b5d87314b8a2589c8720774112382be13c8738ba", last_seen: "2026-12-09"}

	"sha256:66d76cb42448820f6514702fd2641b65c384c18f6a894909db203b203d093d23": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9e0c036d341f4d4aba668acc1372dcc72594e8f864cc93e9e4872d36cb655345", epstein_exposed: "sha256:2340996a7037e77da337721921742150e414c1ec68491dd14dfc3722d2a88402"}, key_hash: "sha256:66d76cb42448820f6514702fd2641b65c384c18f6a894909db203b203d093d23", last_seen: "2026-12-09"}

	"sha256:66f11f5f1c72f8d3d9cdecf341c01fac52c09526cdbdd6129c8714340b0382a3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4f66aaaa70d2fae33def5c312570868a1ed89b135b926febd3ae55b4196cf537", "doc:house_oversight": "sha256:10a6d6594fa95f6a8fb54507cd47431e2fdc877a98e7d7a438b53a5fb55a1d85"}, key_hash: "sha256:66f11f5f1c72f8d3d9cdecf341c01fac52c09526cdbdd6129c8714340b0382a3", last_seen: "2026-12-09"}

	"sha256:67049c07f7a66d219084642adb4374054cb01e2addbef968935ee9d437a1d76e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4f66aaaa70d2fae33def5c312570868a1ed89b135b926febd3ae55b4196cf537", epstein_exposed: "sha256:43a1bde6e6e8a7d5cf24d912e8e821144393309ad65e954fb3dd3a51f31654f9"}, key_hash: "sha256:67049c07f7a66d219084642adb4374054cb01e2addbef968935ee9d437a1d76e", last_seen: "2026-12-09"}

	"sha256:67821cbc0c276822783d582f1f498b4bd4876512a36bcb744fd569efe7a63790": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:23ab1cd6d8247c43f8f5ef114b24f0e767e91f6478aac83b155cdfed286eace5", epstein_exposed: "sha256:129194824e2e7d089ff02f8897a7603b121a36827b11dac230d9ed51183c9b13"}, key_hash: "sha256:67821cbc0c276822783d582f1f498b4bd4876512a36bcb744fd569efe7a63790", last_seen: "2026-12-09"}

	"sha256:67a2c3c84a4877b2329e67f0436d6c6db43cdde57fd9a2abc79f7d3bd49cc01a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:67a2c3c84a4877b2329e67f0436d6c6db43cdde57fd9a2abc79f7d3bd49cc01a", last_seen: "2026-12-09"}

	"sha256:67c5ef64a1068f15e9ed8ffb9d8d3bb2335980eaa64dd8fcd5ec545350fe3103": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:67c5ef64a1068f15e9ed8ffb9d8d3bb2335980eaa64dd8fcd5ec545350fe3103", last_seen: "2026-12-10"}

	"sha256:67d3f9d025574ec52b85fa7a9cd5a8a433481d140fc0b350f7ab8889c5657687": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09728fc51b66e94a4fdb705741ddc95cd7e36beefa55fdccb048a8c9d646a82b", epstein_exposed: "sha256:1a6e1f9dfd0045f571dc72b173ddb373c0a526f35408c065bcafd0282a148cc1"}, key_hash: "sha256:67d3f9d025574ec52b85fa7a9cd5a8a433481d140fc0b350f7ab8889c5657687", last_seen: "2026-12-09"}

	"sha256:6807426249986a7cf92b4abcf6f01ba7396b680a99ed394d0b7f28bfc19fea3a": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:bdd85091ad14aed021e90593954e0e422537edf1fcbfb1ad0d0364e90b817b5e"}, key_hash: "sha256:6807426249986a7cf92b4abcf6f01ba7396b680a99ed394d0b7f28bfc19fea3a", last_seen: "2026-12-10"}

	"sha256:680c8f64d10b67c6f66a72bb96ac76c597febd1dfad98dfdb1d76bb8f45e0a39": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:53cfca387a45234ad757767cabe8fd134dadfcc4ad7d7ceaabb75a636d917be7", epstein_exposed: "sha256:dc7cf8ba7e588db6b9e872de1a1a96c44d997bdb400c5299f12c208e8dd9e895"}, key_hash: "sha256:680c8f64d10b67c6f66a72bb96ac76c597febd1dfad98dfdb1d76bb8f45e0a39", last_seen: "2026-12-09"}

	"sha256:683db71179cfa4ba528a5dd34cb554e3805144d58cc7f284dc91aaa53a343d60": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:044f66a83dc3ac1113b1c4147d82da4fd4f83c255caa59cfa725ae5b135f5f15", epstein_exposed: "sha256:dc9576c247404daeb70fc53d505df112054999394aa3f5d9482271e589ef1a09"}, key_hash: "sha256:683db71179cfa4ba528a5dd34cb554e3805144d58cc7f284dc91aaa53a343d60", last_seen: "2026-12-09"}

	"sha256:6865a2197ba7740db8d9f1fe5f5a37a9f0258e1e6997c730ca934f558c274ab8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8aeaab236989bd7a095476d2d9d7e731ecbb72cc9d74c2a3fa483d988ce1d45f", "doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:e0f387e4fd5819998a96f42ea1f478db7ee1fc2f9522b3899996a8e73bb8c13b"}, key_hash: "sha256:6865a2197ba7740db8d9f1fe5f5a37a9f0258e1e6997c730ca934f558c274ab8", last_seen: "2026-12-09"}

	"sha256:687127c8fda91a195fba97f7e3c2ae96035b0e0e14b90c4764433241a3691f7d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75556bd96784a36fa40c5786862a924698ce0067354d63a3862e3b4691ab0b99", epstein_exposed: "sha256:583177faac60078fc6122f830263c9509fd187b6efe7c332298f600645d06f0a"}, key_hash: "sha256:687127c8fda91a195fba97f7e3c2ae96035b0e0e14b90c4764433241a3691f7d", last_seen: "2026-12-09"}

	"sha256:68c659dfb815bac174f6a01693ef217f7eb7a77a7f328ee19f5de4cab85e69f7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b2f8312cad74535edd1ace37006cf2f4232161889c6ee99e08851c2a522ad476", epstein_exposed: "sha256:77a9bee3d329badfea2c765fbfa11e5dd9f5cf8fdf3887f18ce9faa690aee6c4"}, key_hash: "sha256:68c659dfb815bac174f6a01693ef217f7eb7a77a7f328ee19f5de4cab85e69f7", last_seen: "2026-12-09"}

	"sha256:68dd46db5922a73cd61f044c9736456c8c45fe075333eb80d5cfd244d89a09c6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ff06a59d7f8b491efa238bdd498fd6ddef55a1c3dcbc957abd79d115ed0676d0", epstein_exposed: "sha256:fd8d592539bec3c052b2296f3a19b222a6e781abcfef86bd36ebede354e8a251"}, key_hash: "sha256:68dd46db5922a73cd61f044c9736456c8c45fe075333eb80d5cfd244d89a09c6", last_seen: "2026-12-09"}

	"sha256:69565c8d0bf66e87cc63b39163a7716870e167bf0610df02c80116baa305dd2e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:bbfdfebb0c7e274ef2c167bd506add56d6530e90e5f176410541130881140af4"}, key_hash: "sha256:69565c8d0bf66e87cc63b39163a7716870e167bf0610df02c80116baa305dd2e", last_seen: "2026-12-09"}

	"sha256:6960d3a4f5c192a578624f4560150a80fcd47fd8caac51c031600c2330b939a8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:029bbf25aeb3330ca735332eabf9b0e0303477443c1179ed642edffda93a28c6", epstein_exposed: "sha256:3d2089be78dd762438751ae64f487f156e7ef120d17351c79e8956e9e24422f9"}, key_hash: "sha256:6960d3a4f5c192a578624f4560150a80fcd47fd8caac51c031600c2330b939a8", last_seen: "2026-12-09"}

	"sha256:69717b7480b3429e1bd251f8c31ac58b91897d02aedb1caa1094fb2d5a789e6c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:1b78f8f97aa6aebeb33d9b5aa3be3548b6e2c44b09bd2f771078c1a9d65794a0"}, key_hash: "sha256:69717b7480b3429e1bd251f8c31ac58b91897d02aedb1caa1094fb2d5a789e6c", last_seen: "2026-12-09"}

	"sha256:697eb24128dafe65e1ce85c26a545fee3d9710d44a6f4c13b70fae4eb4c9e74b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:18223b784786cef3f16412e8d28397e4c382ab59b76484da295a95f06b9082c2", epstein_exposed: "sha256:0b72bfa64251eb8a87ff957ea8e2e68e206e535e7ed68ba7c8992eaac101d632"}, key_hash: "sha256:697eb24128dafe65e1ce85c26a545fee3d9710d44a6f4c13b70fae4eb4c9e74b", last_seen: "2026-12-09"}

	"sha256:69939a426d73b8e7ed47836134691b1016feb6757a6ae2a25c7ff9b240fcf9b2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b998a5d64e4316c86aa6652438743dafafafd3c04351deb4f8411006eb8366a8", epstein_exposed: "sha256:d3fbd2c32b86a9c89f6600e7cf57a3dab169cf8093f0e29101bb97b25c982ac0"}, key_hash: "sha256:69939a426d73b8e7ed47836134691b1016feb6757a6ae2a25c7ff9b240fcf9b2", last_seen: "2026-12-09"}

	"sha256:69997646d62a269d1a63a5d493798c4635dc63e183f17b89796bde9d00e1af09": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c74f6779ae21409ef528b67516d54da7491e38b9dd19457b02296a46f7a256f1", epstein_exposed: "sha256:401d2ed6976ffce4fb346a079aacd2acc9ffc2ff976d96b492dede81d1168280"}, key_hash: "sha256:69997646d62a269d1a63a5d493798c4635dc63e183f17b89796bde9d00e1af09", last_seen: "2026-12-09"}

	"sha256:6a006f168d31c35bc838fad519b66089bd716990c9ab06a13f5b31ff6010f4ca": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:563971c9b3ac7316596d68b70db91c4009dfa3f8c2b3430789f891d861e4f84e", epstein_exposed: "sha256:33941493332f98621444aa3cf6a1037fd394f499e72d1ceb8c145fb73f10bc48"}, key_hash: "sha256:6a006f168d31c35bc838fad519b66089bd716990c9ab06a13f5b31ff6010f4ca", last_seen: "2026-12-09"}

	"sha256:6a0d015b2f5b41545f4142aeeffdee98d4489b0ee549bcb7b4871a644fa586a7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f7ad7a38fa8dc41eb8f187395c3ce6cc4461f891645a1ec107a1ccae56e45178", epstein_exposed: "sha256:55eee1b7714cf0c951dd7da9053a3dda32083bf155683a068a98dc1b7878b5b5"}, key_hash: "sha256:6a0d015b2f5b41545f4142aeeffdee98d4489b0ee549bcb7b4871a644fa586a7", last_seen: "2026-12-09"}

	"sha256:6a1796629f752c408757f66c7db29a93ec1d18161c73842143547e67f4a17307": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:6a1796629f752c408757f66c7db29a93ec1d18161c73842143547e67f4a17307", last_seen: "2026-12-09"}

	"sha256:6a72115acaa06ec88626f970dc0551826966d03b10434a0cd809dafbd6f0db25": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c762663a6f8609e1b3833e6370411ffcb97c5ce6847b2f232f96cf829e58eea7", epstein_exposed: "sha256:563a0166a0e183bdecdf6bd06caad28c0af74b8c8040606092bd975c77292687"}, key_hash: "sha256:6a72115acaa06ec88626f970dc0551826966d03b10434a0cd809dafbd6f0db25", last_seen: "2026-12-09"}

	"sha256:6a7935b3bdd9fe97adddd9ee5d6632e548c8c99e8c03a2a1b7838d7f9d2c72f5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4b4c18d60b59768fc4e28c58e35716cb400856b9735ade24975d6ddeb25e6106", epstein_exposed: "sha256:6a796d6a1892b6a8dd9dc8200a7298794e69c9d0b5ea4e292114b33b922c165f"}, key_hash: "sha256:6a7935b3bdd9fe97adddd9ee5d6632e548c8c99e8c03a2a1b7838d7f9d2c72f5", last_seen: "2026-12-09"}

	"sha256:6a83726175eb99328c5e506333c2aa783ed477f2ce101111c17816933e98bb2d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:229fa772d35a79d55c0fb35463dda731bc7e18a73197de25282055d1923c5f27", epstein_exposed: "sha256:68d5c4140f3f76c3d4fdbabe416fb246053d321c10ae92797cd0dfb4157b51ef"}, key_hash: "sha256:6a83726175eb99328c5e506333c2aa783ed477f2ce101111c17816933e98bb2d", last_seen: "2026-12-09"}

	"sha256:6aaaa978a2d75d212b8595ffa02e7c132079ca63377ee4edebabf62826e2904f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c43c52b50cbb29846273d85bd9532598105f1d625d1c71c8b897ab58013675fe", epstein_exposed: "sha256:5f96e16dfc9cd7055eb71b3143153132912d8f4e7992e676fa1bf96b95b21b1a"}, key_hash: "sha256:6aaaa978a2d75d212b8595ffa02e7c132079ca63377ee4edebabf62826e2904f", last_seen: "2026-12-09"}

	"sha256:6aacc4d1b95ce7d23441a6b7f9446c10ddedc6fc09eede2f4f73f0d5625b9112": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:5c873e4380afd6da3b87099f4fb5bf24cc8dc2933a2916abf06ebda86778915e"}, key_hash: "sha256:6aacc4d1b95ce7d23441a6b7f9446c10ddedc6fc09eede2f4f73f0d5625b9112", last_seen: "2026-12-09"}

	"sha256:6aca914e635468bafd5d4cb1e056e475e8ed7aa1884d447b97fb742b90e36a7b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:02c0a5a7a0d267e8f5bd80f221ed2d8c3db7279d02fb378a3bb7a598d393d801", "doc:house_oversight": "sha256:94fd939e0e36bb2e1dd493f9cd0cd9e57996eca8bee5e4aa70a1339f20b3644e", epstein_exposed: "sha256:ffdeb092b7793ee7668f0f568c589893340c3d3a0c87fa7fe48ff0395b40e1e1"}, key_hash: "sha256:6aca914e635468bafd5d4cb1e056e475e8ed7aa1884d447b97fb742b90e36a7b", last_seen: "2026-12-09"}

	"sha256:6aed5526308a6edab5cbe7eaea6e197b462f11178740e728b569830062db1de8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4b1791653fcda03671a912882f32778fabe7c2051fb678d4fa6e29af81c78cfb", epstein_exposed: "sha256:b56f50c5167b4911eed73ff4fdd9d5ff202ac320804e640115d7609def26f4c5"}, key_hash: "sha256:6aed5526308a6edab5cbe7eaea6e197b462f11178740e728b569830062db1de8", last_seen: "2026-12-09"}

	"sha256:6af0ff31bae6ddfed677ca4a4dcd74bea475ef80d99e828d930030ebc8393d12": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:20fc509616295fe70468f7f099549a15cc969b350e2ca320362b16a395deea49", epstein_exposed: "sha256:d7175abca35c509af70ac5abfb0bd69bd72cf7ab3cc2100da02c54ee3ccd757e"}, key_hash: "sha256:6af0ff31bae6ddfed677ca4a4dcd74bea475ef80d99e828d930030ebc8393d12", last_seen: "2026-12-09"}

	"sha256:6aff2b71d7ec49830375933a243459842c9ca4c45020397a37cd4637955566f5": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:6aff2b71d7ec49830375933a243459842c9ca4c45020397a37cd4637955566f5", last_seen: "2026-12-09"}

	"sha256:6b204804839ceafe238e375ad1dc10a7b6edc3d820d84970aa5a493b80948224": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:486761eb9b56d55cfb178ed309b19475a1fd5c6c04d91bd86c223102640fd3d2", epstein_exposed: "sha256:5dd51395ea02ca0dd2e705537252e36f6fe0d11be52e3201fa1606b9dbb85252"}, key_hash: "sha256:6b204804839ceafe238e375ad1dc10a7b6edc3d820d84970aa5a493b80948224", last_seen: "2026-12-09"}

	"sha256:6b910191200c3dffbe333c3190626bbcf49544d515ab863fe9c352bca7e37c0e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7aac4009d68f5ca76be1d7dc6f48efcfdd80b219becc45331bc83f61daa87fa5", epstein_exposed: "sha256:78048d9c8b26fffa8046f9f4b7f36d439cdd3376a4fa97f5e90ac418d70a3df8"}, key_hash: "sha256:6b910191200c3dffbe333c3190626bbcf49544d515ab863fe9c352bca7e37c0e", last_seen: "2026-12-09"}

	"sha256:6ba4b1fb0ea5faa0caa59d814f8dae048a0cea8e629397ce3dae57992c8f5ee3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fb1b75214584225f9991d614e64516d650ae209e881bdec069450c1dd0235f9b", "doc:house_oversight": "sha256:1067f956c344498fefd8a7199b0ff66a563b5b3f7c75961758376abff4792bff", epstein_exposed: "sha256:b334272dec3f2b4a3babfabb98447c98a4dacd682bf984cbd19a17a49d26836e"}, key_hash: "sha256:6ba4b1fb0ea5faa0caa59d814f8dae048a0cea8e629397ce3dae57992c8f5ee3", last_seen: "2026-12-09"}

	"sha256:6bed925880b3c54c056a1dce912e5819b4434fd8453a8372eff5f8a66fa7c76f": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:6bed925880b3c54c056a1dce912e5819b4434fd8453a8372eff5f8a66fa7c76f", last_seen: "2026-12-09"}

	"sha256:6c07f2333921dbb316f08c14777a9a1f6ad22fb70424774a906991cecd682637": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5e289109424be20ba5615b79583b15aba56b9e5e996e77b4ffc700af270c8059", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:5eea2fa118372b0c62ee29ecd84a619d3bcb8ad9f9b7ad43fe17bc291bddab76"}, key_hash: "sha256:6c07f2333921dbb316f08c14777a9a1f6ad22fb70424774a906991cecd682637", last_seen: "2026-12-09"}

	"sha256:6c5485c6d3cd456d3de7b8a3dff8258cf0367d970dbcc5d133434c3310b5bd12": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:6c5485c6d3cd456d3de7b8a3dff8258cf0367d970dbcc5d133434c3310b5bd12", last_seen: "2026-12-09"}

	"sha256:6c77d9fb19e8307bc725a17066e99ea227a5034c9dd61a1a04c0c4d250baf74b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9c46f4a7d3f5c8ee03c4cb70db2c003ed591dc8a10d243165ed9699477e13824", epstein_exposed: "sha256:12d47b7d29143f3db465f7a30967c71b9939a337b08a431ffaafaffa23849b1f"}, key_hash: "sha256:6c77d9fb19e8307bc725a17066e99ea227a5034c9dd61a1a04c0c4d250baf74b", last_seen: "2026-12-09"}

	"sha256:6c9193a9cbd0643b296d1544d8d4ad78216821d8d3abc653aaf325cb35242921": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7b6f2bcb5d26cb449e21d9af6a8ffd508aafdc91eef6d26266b158fd4365ea42"}, key_hash: "sha256:6c9193a9cbd0643b296d1544d8d4ad78216821d8d3abc653aaf325cb35242921", last_seen: "2026-12-09"}

	"sha256:6c933dd550bc8dfd9fa08e53ab61b90f5d274b9f306be53bc228133b3574e354": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:a3cb92865c15ed2d7c054c15f420e17d1209678639263866817929401bd1669e"}, key_hash: "sha256:6c933dd550bc8dfd9fa08e53ab61b90f5d274b9f306be53bc228133b3574e354", last_seen: "2026-12-09"}

	"sha256:6cb370ddbeaa98ab1922d9adff2668a11d8236a4e98dc58c109e75964124aa4a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:18a1071389383fd53d7729abae3dc0151cc4b08216dd9ffe3497e90a2e392c28", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:025216ff245e51459940eb960cf44052b0f4851f7929decfbe58dc6944f86720"}, key_hash: "sha256:6cb370ddbeaa98ab1922d9adff2668a11d8236a4e98dc58c109e75964124aa4a", last_seen: "2026-12-09"}

	"sha256:6ccab2f091036a9e2cd77ca6d0939ba1b8c5a80bb887c18a477fe69b300521af": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aca6f85dc39f47574a91715f25b13372985e960ac008c821b5c624b2eca87fce", epstein_exposed: "sha256:f10511d66ae0a5d2250f01f7486733125d463dce8104651edc2c4c3d0b373289"}, key_hash: "sha256:6ccab2f091036a9e2cd77ca6d0939ba1b8c5a80bb887c18a477fe69b300521af", last_seen: "2026-12-09"}

	"sha256:6d0e9290d2638f37e8624c263559d23d2269f37a4c03c8c7cf3165147b8a7515": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ed4ab0caab581332e44681993c78e62230d1e1c64a3c62ce540674cc72fa3b1a", epstein_exposed: "sha256:53d2fa6eff4421920e1183f2e798ea31e1ff1b4528e41ebd4eea34896cc61b4a"}, key_hash: "sha256:6d0e9290d2638f37e8624c263559d23d2269f37a4c03c8c7cf3165147b8a7515", last_seen: "2026-12-09"}

	"sha256:6d1ca720c3641ebbac15ae992ec61875bdea39cdb5fcfd97b5628a703a1e2616": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5f13d720c0d5c962f1596ba0d688067569b64c3bd3e5ea2c0c20b089be44e82d", epstein_exposed: "sha256:d04b82fb08db78217da3c7beb6f5f681ab69176dd38839080b0599e5ddf07e91"}, key_hash: "sha256:6d1ca720c3641ebbac15ae992ec61875bdea39cdb5fcfd97b5628a703a1e2616", last_seen: "2026-12-09"}

	"sha256:6d2e41def94b428e3bbe9550a09a10afb51acda97e404619d84ea4b2558dd92b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:a219c4a747f4032ffa95551c5c82ac43d1a777ac6a2f898d799ac33732577937"}, key_hash: "sha256:6d2e41def94b428e3bbe9550a09a10afb51acda97e404619d84ea4b2558dd92b", last_seen: "2026-12-09"}

	"sha256:6d630cb80a702924d006bc62d12d8b942705ca7b41561a511b45f6054253f753": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5c269e526c5775c8ae97064630c653209f8aecffca9e78c3b668734d15d48307", epstein_exposed: "sha256:1d9b517a07d016155e09db2bb292298c56c546d2da32c3dcb0f7263ca9b66d8b"}, key_hash: "sha256:6d630cb80a702924d006bc62d12d8b942705ca7b41561a511b45f6054253f753", last_seen: "2026-12-09"}

	"sha256:6d807c375839d26e0cfc4425d3f8a6463d5e0635b3aa8618d2c184a513202245": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:87659627d8eccc2923233d335a66d32fb889c249492ca5933467ed263ea762a5"}, key_hash: "sha256:6d807c375839d26e0cfc4425d3f8a6463d5e0635b3aa8618d2c184a513202245", last_seen: "2026-12-09"}

	"sha256:6d910f19b24a64f232b950e69715305494ced1cbbff8a3e74ae80c47854d9054": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5f01c35a9ecc5183bfd7303f929d73c7b9e87f32d3df3ecae2f5eae71fa6d2f7", epstein_exposed: "sha256:128e64dbb6c09a2990e166647adb983c24c1fa97a584d51725a13eb34a9ce71c"}, key_hash: "sha256:6d910f19b24a64f232b950e69715305494ced1cbbff8a3e74ae80c47854d9054", last_seen: "2026-12-09"}

	"sha256:6dbd01bee45cc21a254a6dafd09b0cb896480f0093f787877f5d0a5a84867538": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aa0f96b5046814060d49e15c05a4740d3263cfa3786362acef5b7f0c663c9e0f", epstein_exposed: "sha256:761a9eb7db524c61d18c93eae42005517546473cbf2ad3e6626dc9fe80a4d838"}, key_hash: "sha256:6dbd01bee45cc21a254a6dafd09b0cb896480f0093f787877f5d0a5a84867538", last_seen: "2026-12-09"}

	"sha256:6deac7a95925cd2e59d436c5a96c6dae19f7bc995b17a0db1437c9eaca2b2261": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ca2cd68e27619b2a59fccf738da490d63cb7778512d6fbd05c118cf9f3b0126e", epstein_exposed: "sha256:4e9258cfbb9b5ba9cf30523cc687a8f300d2871099d54afa71eb27ffbdb39cc1"}, key_hash: "sha256:6deac7a95925cd2e59d436c5a96c6dae19f7bc995b17a0db1437c9eaca2b2261", last_seen: "2026-12-09"}

	"sha256:6df94f3583091d0f072212f8c02d0a29ea4ced45b563fc74627e3775eca2b266": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e9875b670d826d63a6ae2f61cf95a3ab9264a9e5fe72cbd902932e433db47048", epstein_exposed: "sha256:423079aa75c9c652c6d32ae2f6fada49fcf57c8a9317b40948a493502ec0be89"}, key_hash: "sha256:6df94f3583091d0f072212f8c02d0a29ea4ced45b563fc74627e3775eca2b266", last_seen: "2026-12-09"}

	"sha256:6e055813891b38501973f89eaea6b42d4a819de7364eb7ee325af3fb6097e023": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8df8eff7e3e43c30990ac92febc117279efeab915f86a1eaba8e7c9d815846ff"}, key_hash: "sha256:6e055813891b38501973f89eaea6b42d4a819de7364eb7ee325af3fb6097e023", last_seen: "2026-12-09"}

	"sha256:6e47af7a1e6a23fb37a6e094d20d9177834eee2a948b4d0593eb537a5090b741": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:abb0f6be071c9e45449dfd84ef4b8b054af29bf92340b58e6f65108562da2197", epstein_exposed: "sha256:6a83d56cadd9398cb9952891a0ba587bc8649fa691075b6f504028c225b39d16"}, key_hash: "sha256:6e47af7a1e6a23fb37a6e094d20d9177834eee2a948b4d0593eb537a5090b741", last_seen: "2026-12-09"}

	"sha256:6e6b5cab8550255dea6624e63b8b41c15bdf5450f0b290fd891eebb7a7518d49": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:33f85a60fc2471e5f5906c68fdd1ec032da52d018c99409660f217d844e70599", epstein_exposed: "sha256:a842326f3f75b995d5ac1b1db4711dcfecc2b5a56f377630bbc8d34911f60b8e"}, key_hash: "sha256:6e6b5cab8550255dea6624e63b8b41c15bdf5450f0b290fd891eebb7a7518d49", last_seen: "2026-12-09"}

	"sha256:6e6e8f198f384d8524589504edd19e478f6f84a2898932501dc78acd81aaae0b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6fa9c483cd36e695e79aa69c2f862366baedca37d2325c6ea27edb29910d210c", epstein_exposed: "sha256:ed4181ebd98294923bb8276c9880a0a92a505fb1740accc0b463c5b127a13e5b"}, key_hash: "sha256:6e6e8f198f384d8524589504edd19e478f6f84a2898932501dc78acd81aaae0b", last_seen: "2026-12-09"}

	"sha256:6e8f5df2a298db769dfbf27d9b4a57f368a1fef7107263032cabf98fa63afa67": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f9f08a97f35f9f4b2ef92d7a7bf237a3ab752a69a978cfec53bbe34330a87784", epstein_exposed: "sha256:3f3a6e185c4b741efe750dd70a5aea9c64092e68e48626e0cd6d609d38bf19f6"}, key_hash: "sha256:6e8f5df2a298db769dfbf27d9b4a57f368a1fef7107263032cabf98fa63afa67", last_seen: "2026-12-09"}

	"sha256:6eacb612d0217948c14ddd3467fe2490ad96802fe39dde5b2652f1fa5a14f569": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:ea2e9a6f9058fbe6fe2c158f7dc463a12016afe34c2706eae7e5b4ee30e4a956"}, key_hash: "sha256:6eacb612d0217948c14ddd3467fe2490ad96802fe39dde5b2652f1fa5a14f569", last_seen: "2026-12-09"}

	"sha256:6ec48397734e9ec2a5012ba0dcb49338c921b43ac4573afb6c83adb49486059a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:1ef4a086a9eecc24a74bed3f8194540b38d06052c17451353c132c91d29a205e"}, key_hash: "sha256:6ec48397734e9ec2a5012ba0dcb49338c921b43ac4573afb6c83adb49486059a", last_seen: "2026-12-09"}

	"sha256:6eccb6c0e83fb6bbe3171a53b3367009220e37346419607b489278af3ac3a469": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1439b8f3ab9f0d208eaec109627be11f2bb1440ef080a28b867094207fa2a426"}, key_hash: "sha256:6eccb6c0e83fb6bbe3171a53b3367009220e37346419607b489278af3ac3a469", last_seen: "2026-12-09"}

	"sha256:6eddb703b1847029b19e12d2689b76d8f7953e3cf6dbd1e03d1cda88e4dc9778": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7c373b0ce00b9e4143ee3b22845b427d4749f1a941ac35427d96ab5a79fa6a50", epstein_exposed: "sha256:8180d45c93582647e3af770a98db75d71041e8d5de1aaa526b97b9f7187dcb5a"}, key_hash: "sha256:6eddb703b1847029b19e12d2689b76d8f7953e3cf6dbd1e03d1cda88e4dc9778", last_seen: "2026-12-09"}

	"sha256:6efa6642d70a0adb28dc707668e202914cccddd9fd73ff6904107e2a0b84475f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:976d9b80cdba6bf9a81361213b41aa07d7317d2356e9cb0a8536bb65dd942f51"}, key_hash: "sha256:6efa6642d70a0adb28dc707668e202914cccddd9fd73ff6904107e2a0b84475f", last_seen: "2026-12-09"}

	"sha256:6efd134010676e1009d628826ff7936ccfacda777fbfa7c021046c5b6ca80a58": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e3ff721aa5ed05aabbffa8006aa52c66ac7119e23734f34b1aa043e067706ee5", "doc:house_oversight": "sha256:359d228cbf9a2226fe5213750e06061d8bbff43a01a5721841f10f44b6fc8b77", epstein_exposed: "sha256:3a719a16d74c80eca401702ab01446ba863b364d35e6c2a0c87489841d8a9c3f"}, key_hash: "sha256:6efd134010676e1009d628826ff7936ccfacda777fbfa7c021046c5b6ca80a58", last_seen: "2026-12-09"}

	"sha256:6f3ba4b00c47f1de25ce1a33a3e58ce88517e8a83b132a7bdc4d7dd488fd370f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d07dd101e6184123f7e118b49f2c70e1a39cfe979308744d90cc3b1fb1e86405"}, key_hash: "sha256:6f3ba4b00c47f1de25ce1a33a3e58ce88517e8a83b132a7bdc4d7dd488fd370f", last_seen: "2026-12-09"}

	"sha256:6f4856d629141df4cf217ca3bb8ce3b8b902969cbe63594129723afe7dee5968": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fced6008ec03534f480b9b92aca4ed79a29cc02f5a4d8bd550c1db0b1185e670", epstein_exposed: "sha256:343ad00cbfb12bf135b3e252eb4a5d5520afacf764d0b5104695a1cf0d899891"}, key_hash: "sha256:6f4856d629141df4cf217ca3bb8ce3b8b902969cbe63594129723afe7dee5968", last_seen: "2026-12-09"}

	"sha256:6f7a7c5ec42b35eb9ecf0115e8aac92ef5c1c3e129e58dc8735ef2a13ef3d01e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9b7ed09ff98028be0f83634649e3abe0abba6f8525b34e5a36fba62a4ac904f5", "doc:house_oversight": "sha256:a0d1ab345049dadd166e6756890cfeb0b7bff47bc38d88e30abd2cd94cecba31", epstein_exposed: "sha256:7c6bfb0f8dfd298a0185a5e9d88e2e24b03c98a679c43100ae08349127c78ebe"}, key_hash: "sha256:6f7a7c5ec42b35eb9ecf0115e8aac92ef5c1c3e129e58dc8735ef2a13ef3d01e", last_seen: "2026-12-09"}

	"sha256:6f8f6455d07a6d77f76437ed64882d6b43341b42e34a9c440483901744821252": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7c49985f0fd661c14191a639645c024481758f142b11289635f5b5cd4623a399"}, key_hash: "sha256:6f8f6455d07a6d77f76437ed64882d6b43341b42e34a9c440483901744821252", last_seen: "2026-12-09"}

	"sha256:6f9e1592edcd7ace33f8c39e409f2fb9d073265536ef2e091f9ed13da077a962": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:171b5925a09a4b8430c1cdfc7a72a7250c921c78c75585e4c693d1d1f9e83a8b"}, key_hash: "sha256:6f9e1592edcd7ace33f8c39e409f2fb9d073265536ef2e091f9ed13da077a962", last_seen: "2026-12-09"}

	"sha256:6fd39015b47be261f92eb9a02e5d881430e03b35561a645a5542f201cfd0121f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:487240adc209a4e55a5a398359c34e4680bc2b9b0172c326a138b34882e37be3"}, key_hash: "sha256:6fd39015b47be261f92eb9a02e5d881430e03b35561a645a5542f201cfd0121f", last_seen: "2026-12-09"}

	"sha256:701e6f25a76e5f190dddc1e9808fd77dcd54fdcda6f4532ba24b47ebb35eb68d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0c9e812952f06a7500cdc66ec843444dc6d8485593111dbfa3dce0488ab0a595", epstein_exposed: "sha256:92cde6a97471f46479df49753ae449af137ddfc6a9fdd533e1e37a2a6e92a5d7"}, key_hash: "sha256:701e6f25a76e5f190dddc1e9808fd77dcd54fdcda6f4532ba24b47ebb35eb68d", last_seen: "2026-12-09"}

	"sha256:703a23fcb7b4559a91c73cfa10c04e9ca655c9e72ec540f9965cdc072ac03c02": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:703a23fcb7b4559a91c73cfa10c04e9ca655c9e72ec540f9965cdc072ac03c02", last_seen: "2026-12-09"}

	"sha256:70720884280620d328cf6efdfb8ec9c124a323c55c60685235efc5a4d9c24a3e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d6599dba5178ad8685f8501e05c92d32e52338c59cdbc17ae90b2ac1616096a2", epstein_exposed: "sha256:fbde4e2e2048ca53bd3bb053d1ba83ff29a7b4f8edc44e8edf6ba982c595271f"}, key_hash: "sha256:70720884280620d328cf6efdfb8ec9c124a323c55c60685235efc5a4d9c24a3e", last_seen: "2026-12-09"}

	"sha256:7079109793d809e7b75543d7ec240a91da53931ae61142a87b641c02826bec1d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b6dedbf801d17cf0fdb06c14ad3d8ea6d0da0f235f06f9867da6885f6029799f", epstein_exposed: "sha256:df0876566bfb92d16b423c461ed85fcb0ec523e25408d1caec6a69c7ecc28c19"}, key_hash: "sha256:7079109793d809e7b75543d7ec240a91da53931ae61142a87b641c02826bec1d", last_seen: "2026-12-09"}

	"sha256:70808fc5f6a14aa3314b01d7a90ef38d17e2756a3504a8b2de292e11b68456dc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:209f51d5c3c8410eef820ee07e777d2a955b2ae5469bf0da03c364cf4430b4e4", epstein_exposed: "sha256:e3c5896316b7f98c0218ca35555d88c085738de95d8e0c1d428f1e079bfa50b0"}, key_hash: "sha256:70808fc5f6a14aa3314b01d7a90ef38d17e2756a3504a8b2de292e11b68456dc", last_seen: "2026-12-09"}

	"sha256:713db157fd927394f3bf7c8bd1fbc31c8d43d961780eea4b5fbec6d3cff73802": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f9b150e58576744dd2413e96541078a26fbbab3721d2b0f33654db7625fd7f1a", epstein_exposed: "sha256:e024c672ed6cc2e257d070df94e6c193904c130c3dc6b5dd1e8bb1e06d4d3ec1"}, key_hash: "sha256:713db157fd927394f3bf7c8bd1fbc31c8d43d961780eea4b5fbec6d3cff73802", last_seen: "2026-12-09"}

	"sha256:714ec2d08bf313630658661f7c5566c8dc63a76a6b21dc6b5baf8d579b4b53fa": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5ae96367ee80a814b65af6e4c2de6ea0e10d148036b0315cb7b343bacd6578aa"}, key_hash: "sha256:714ec2d08bf313630658661f7c5566c8dc63a76a6b21dc6b5baf8d579b4b53fa", last_seen: "2026-12-09"}

	"sha256:71601f1f6b64f4c6396d1cd3d9d6d5c007d6d4a8aca022de44b26e7708f84c20": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:532cc6aa707a3164c23e10cca35956c7067bd064d3db2e7df1054fca620d3669", epstein_exposed: "sha256:226f5c23ed259d1a99d974d0be0628dfd0b02148c487fc68baa4cc7ecf44f531"}, key_hash: "sha256:71601f1f6b64f4c6396d1cd3d9d6d5c007d6d4a8aca022de44b26e7708f84c20", last_seen: "2026-12-09"}

	"sha256:721cd6bf360147df6d394e0bcdc652df11d9da65d1a4542de5017ef37e84b3bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b4bd8d9c138f7ba78c2e73d30f44c93382fdab495df85810f57585b60a484c9e", epstein_exposed: "sha256:636d54de8727c55397d462c45d0212087031b2f998df07c4ccd2a99e17915704"}, key_hash: "sha256:721cd6bf360147df6d394e0bcdc652df11d9da65d1a4542de5017ef37e84b3bf", last_seen: "2026-12-09"}

	"sha256:726f201ffdceb9fd7499204e9f583d76eb11a03c9bc71a8200c47d4e910a98c3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5c7e47c5343ff703dbebc2a99e3ce1de944649af3b002bc0fe3a5069cd6f6342", epstein_exposed: "sha256:2f61dd1d9c59214c5cd649e5cce066a252eb819c4c53d76b080888212ee4aebb"}, key_hash: "sha256:726f201ffdceb9fd7499204e9f583d76eb11a03c9bc71a8200c47d4e910a98c3", last_seen: "2026-12-09"}

	"sha256:7273db36fdc1085d98d39fcf679ae5f0be0cdd7f2235b8b94faf88462647110b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:29f526255ce182e1416e0a932d0bbfcb82872924f5c15050740a87faf45249c3", epstein_exposed: "sha256:bc96dc06ef39fc3f3d952ec26f9deac20cedc8199d5fa1583f161da010be49fb"}, key_hash: "sha256:7273db36fdc1085d98d39fcf679ae5f0be0cdd7f2235b8b94faf88462647110b", last_seen: "2026-12-09"}

	"sha256:7278fc7a0a966e15842097327916d48fde1c8af22caba859775c18d6e15a792f": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:71526bd1200fd22ea480f8f47768ff4badcb348bb85e27aa6974fd6c28f5c556"}, key_hash: "sha256:7278fc7a0a966e15842097327916d48fde1c8af22caba859775c18d6e15a792f", last_seen: "2026-12-10"}

	"sha256:728fd9e0f875eadf544b3332ebf3e69525ed6c189b3dfed9b175cfb212e47ab1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f4107fb4d6c4cf1dfb0687eabdf3f5c480c0df4b162010d79dd40c1d90015ceb", epstein_exposed: "sha256:b7f117c81ab1608ba6410117f9390149aff944bda1ee4b1cc4486eafa2a4992f"}, key_hash: "sha256:728fd9e0f875eadf544b3332ebf3e69525ed6c189b3dfed9b175cfb212e47ab1", last_seen: "2026-12-09"}

	"sha256:72933bd63ba7460e5150cd6ca4c41489ee142be7d56f5396211c0417259bd6fd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:d319ec44741891261bf1d00d6a92ac2566462a7f6982b53fb6b0edf210d488fb"}, key_hash: "sha256:72933bd63ba7460e5150cd6ca4c41489ee142be7d56f5396211c0417259bd6fd", last_seen: "2026-12-09"}

	"sha256:72b69e45eb33b2c0d6fee0f74c11a3284bf7584a1a39d2820d2433b7fcaddea4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c701931b9ba429fdc4813d2938fe128a3a9adac105f3106b8ea424547fa98829", epstein_exposed: "sha256:668f86ef7b84cdb31bbf9cfc5a208ac8e3bf88690f3f797e66ec8012f46dbb94"}, key_hash: "sha256:72b69e45eb33b2c0d6fee0f74c11a3284bf7584a1a39d2820d2433b7fcaddea4", last_seen: "2026-12-09"}

	"sha256:72d54672c63c7becca519709df2a582d09b98537d95bde7f3cb77a1c1222ca7b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2144ed7fbdda0fa7fc82219a449788ee1eb22d9d6781e3c7922dc40f507638af"}, key_hash: "sha256:72d54672c63c7becca519709df2a582d09b98537d95bde7f3cb77a1c1222ca7b", last_seen: "2026-12-09"}

	"sha256:733915f542a97b2688226dedb760605613c0062ea311d53e7eaa515f26a0c6b7": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:733915f542a97b2688226dedb760605613c0062ea311d53e7eaa515f26a0c6b7", last_seen: "2026-12-10"}

	"sha256:738c7e600b8b075f194676856e19aecee8ad949ac3faa069a0eb536aa3dd439d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d3f120fe9dfdece1d554647bfdc16395d3131e44b51f418bf20e7a18cbc37891", epstein_exposed: "sha256:8b6a74e60239f039cc7b357dcde863bd31e46db5b7ce15e8e36826c761814c10"}, key_hash: "sha256:738c7e600b8b075f194676856e19aecee8ad949ac3faa069a0eb536aa3dd439d", last_seen: "2026-12-09"}

	"sha256:73a9ed8377cade4332c09e9a40bcb0f4ac6cf44c35530d0be1efabdb7b6f62e9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1871c4eaef832405b0e3e44642eaeaa16d9acae41980c3f2bdb8e02e70cd7759", epstein_exposed: "sha256:c1a99d9c5317daf200fa53deb956560c96aa3ba1dbf6ef325dddb84c8dc755a3"}, key_hash: "sha256:73a9ed8377cade4332c09e9a40bcb0f4ac6cf44c35530d0be1efabdb7b6f62e9", last_seen: "2026-12-09"}

	"sha256:73b5be987d0eee181cec748bbf83bffc7654eebdfb1b30e644be9029040f7a6e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:67d5ad345b5bf6cc71854602f935d3198b366d48739eb6815451035729310335", epstein_exposed: "sha256:aa5b5cf4d4ceebe0a7841894eebec43449cf4c46cfa795de25f5d289425a4f2f"}, key_hash: "sha256:73b5be987d0eee181cec748bbf83bffc7654eebdfb1b30e644be9029040f7a6e", last_seen: "2026-12-09"}

	"sha256:741cfe8511c4ff79217c38eac86a85d86cde871ed0079e39ccbc427d20d5f4fb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d81ee6993487eae83b1b6f48aef142b305cf6918ae34e9cfc7b9c86fcc8e059d", epstein_exposed: "sha256:dea6843a36b3bad4301a13cbc4a78484145aa670553b117d7a8d00abb35d4bc3"}, key_hash: "sha256:741cfe8511c4ff79217c38eac86a85d86cde871ed0079e39ccbc427d20d5f4fb", last_seen: "2026-12-09"}

	"sha256:7448815468032ff5186dfe0c301f32ab281f4a0c18942dfae055eb6750aa3916": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bb6b0be48888155b761099d6e6278fe896bc591d38487845a807acd44543749b", epstein_exposed: "sha256:296cdb695b325906979e3a66ca09b1e866db94beeabc54d3ba05e71d965216ca"}, key_hash: "sha256:7448815468032ff5186dfe0c301f32ab281f4a0c18942dfae055eb6750aa3916", last_seen: "2026-12-09"}

	"sha256:74806412e776a6b8abb1cce2fe1c055ae7f8a4b022710bb31aef7ac40e3d2c36": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:de7164f7d1ff659429c3deff8e2bee731c3f4fdb37e7489162ddbd34252f7679", epstein_exposed: "sha256:2a63a40bb3b5ce3760eb2a4aa65eff605a37592474ffdb400ce1c4b8250ad3fa"}, key_hash: "sha256:74806412e776a6b8abb1cce2fe1c055ae7f8a4b022710bb31aef7ac40e3d2c36", last_seen: "2026-12-09"}

	"sha256:75358a9e13768443ad536c9deb601615658d039139f61fe41664410a31574766": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:090115b1646a043a0dbc50fc9eeb973fb5749994ec7b88d27ad99cab71d59947"}, key_hash: "sha256:75358a9e13768443ad536c9deb601615658d039139f61fe41664410a31574766", last_seen: "2026-12-09"}

	"sha256:75512d9de4f289aec3cb7dfe47e34e6286f2ccb47f8ff0ec78dd791c8752626a": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:a1684d85323dfaecae2e25c803bfcface53a792771f5ca46575fa496703622ff"}, key_hash: "sha256:75512d9de4f289aec3cb7dfe47e34e6286f2ccb47f8ff0ec78dd791c8752626a", last_seen: "2026-12-10"}

	"sha256:75740730e7961e000262f1b30b2998dd180855bc93026712d092cd5fc161e584": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:632a76bb1d72f76ce96f6103be45fa723c3df17b22a6088f03e78f50695d6e24", epstein_exposed: "sha256:7bbcc44af9ae0fa252ca6a3ef5450292a821f5b89466ba1407884d4393976ed8"}, key_hash: "sha256:75740730e7961e000262f1b30b2998dd180855bc93026712d092cd5fc161e584", last_seen: "2026-12-09"}

	"sha256:7604d42a0e185041320198e1597ba22e20cc4bc981ad05b897fc9eb62d31a0fb": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:7604d42a0e185041320198e1597ba22e20cc4bc981ad05b897fc9eb62d31a0fb", last_seen: "2026-12-09"}

	"sha256:761fb2d36214508e6cf470ef3c2bfef184c50096390f8f65cf3277585687cb61": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ec17c33d91c67f933376c8f6a4db592924b4b1b36e64d3df90ab8e62f59960d0", epstein_exposed: "sha256:e7e6e887a98dc8b1ab4cc83e09651c26822c51bb7e01c8714ad62ed63df07a4b"}, key_hash: "sha256:761fb2d36214508e6cf470ef3c2bfef184c50096390f8f65cf3277585687cb61", last_seen: "2026-12-09"}

	"sha256:7691f7b627df90040fbdb25b0eb1b91a8de8703f122828d2ea037fbba32b10f9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:373de57564f6d06f5733d9d2b72fd7c4a694a4e03eabd9d24f111a2c3c39acb2", epstein_exposed: "sha256:f113dc46ed089bc9db947e3dfea1fa4e0fe59f387e7a9592a93bee641bbc782a"}, key_hash: "sha256:7691f7b627df90040fbdb25b0eb1b91a8de8703f122828d2ea037fbba32b10f9", last_seen: "2026-12-09"}

	"sha256:7693d05e8a7400c2522eab36d649cfd086c290d8dda45be41dd87605215cc942": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6e735f41b12d9cf3197b53b512df4e0cf1ade9c08cf7ca1f16461afa3d674e50", epstein_exposed: "sha256:1c97ff2dcd23b99ff6f9954fabab0111ac196eed9b99e0340185272486901946"}, key_hash: "sha256:7693d05e8a7400c2522eab36d649cfd086c290d8dda45be41dd87605215cc942", last_seen: "2026-12-09"}

	"sha256:7699f8fb3350a4cccbd7823a47347c24e8ffcac56b57e41cebd134fa509565db": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:41e0200f6ee9f7768413dca2c34a1ece1c2fbd090f53c469b2ab5a8f8981119c", epstein_exposed: "sha256:fcc9d3b51d683b8da1a3f14e4ab8aa66c844affdea988350e58c7ace5c3ffcda"}, key_hash: "sha256:7699f8fb3350a4cccbd7823a47347c24e8ffcac56b57e41cebd134fa509565db", last_seen: "2026-12-09"}

	"sha256:76c560aa916e66e843b402ae26cee8715ec6d27b6d5ba0cc1216e4038498d4b1": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9add48945e6c36b464316d392c0b072428558932119a1d1b59b4f17a17ac88ff"}, key_hash: "sha256:76c560aa916e66e843b402ae26cee8715ec6d27b6d5ba0cc1216e4038498d4b1", last_seen: "2026-12-09"}

	"sha256:76d6a63d66c25b6ec36b752e6eafae04c006b34c3fb397c06dd62404fc99ddd2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e6fc31f9b8089bf6bb62690ec71abe1a8d92f5fa858a97043d8faef9243142d4", epstein_exposed: "sha256:418f1dcc906c12ce769f389d6d333f53d604c8a18813db8f5d2714ea0bc7ab42"}, key_hash: "sha256:76d6a63d66c25b6ec36b752e6eafae04c006b34c3fb397c06dd62404fc99ddd2", last_seen: "2026-12-09"}

	"sha256:76e2ed4244451f6f52d7efe142a10b7c5c76f70caf882f1a83a81f31b72eb85c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8602d86805b8b8334871b208e723d0e36ff1194b290380f8e2140514d57ef051"}, key_hash: "sha256:76e2ed4244451f6f52d7efe142a10b7c5c76f70caf882f1a83a81f31b72eb85c", last_seen: "2026-12-09"}

	"sha256:77612820b6cedb38328311461809ceccf08b22cb4c0b52429d3184d7b41907b0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c2f66e5c6e606d589f5f679c156b36522c2fb5f8b99e54c4854839c291285838", "doc:house_oversight": "sha256:94fd939e0e36bb2e1dd493f9cd0cd9e57996eca8bee5e4aa70a1339f20b3644e", epstein_exposed: "sha256:51d180dddbb530f8e078f9b86b2250e10f7290253b25e3aea087397c6384e252"}, key_hash: "sha256:77612820b6cedb38328311461809ceccf08b22cb4c0b52429d3184d7b41907b0", last_seen: "2026-12-09"}

	"sha256:77b523120a1cb54cfffdf42ec69e3a508b9cc5f61f7479be560a36a456ed9942": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a6bccfbfe4a494b74f45aad08d833881b913b79cd2d62aab13c70eb20f6c8016", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:b599fab82b58fffec8fa2e0ad8f07bbf818017b0d17e8118c4f5907e493da55b"}, key_hash: "sha256:77b523120a1cb54cfffdf42ec69e3a508b9cc5f61f7479be560a36a456ed9942", last_seen: "2026-12-09"}

	"sha256:77e89ec8f734652dc486bcbda900679cca51bd9bf1b782104af345de2c7d7718": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:37e7fbc63320975c5059cdff308a096200a384107c212e0d20566a05af8bd6cb", epstein_exposed: "sha256:7a5435e650a03a120747038d09485315c5c203c3d555a9f6ab64729305d4e505"}, key_hash: "sha256:77e89ec8f734652dc486bcbda900679cca51bd9bf1b782104af345de2c7d7718", last_seen: "2026-12-09"}

	"sha256:7815e81f957892c726e71297fc93dac5ec4edd9f743fea1335d4a643725bc7db": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9aeed981600e48d1e2f307ceea953c790241b2eaab0edb7bcd3ec98d5a925835", epstein_exposed: "sha256:7731492bd7ce17753f0e08f6d5a60b1acbd440a3a5bac003be99b9169524bf59"}, key_hash: "sha256:7815e81f957892c726e71297fc93dac5ec4edd9f743fea1335d4a643725bc7db", last_seen: "2026-12-09"}

	"sha256:78246b889a4f0438fffc2299b2e39b494c224133d60bd43df4947ac634e2fc80": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2144ed7fbdda0fa7fc82219a449788ee1eb22d9d6781e3c7922dc40f507638af", epstein_exposed: "sha256:3d664e269637b8e59775d77538c3436032f5a26a1ded915fd7b79da74c0b8e93"}, key_hash: "sha256:78246b889a4f0438fffc2299b2e39b494c224133d60bd43df4947ac634e2fc80", last_seen: "2026-12-09"}

	"sha256:783880fbd23406e4b6dcc0b72afde372ef0f51c817abdca6708302f7c0a6b91e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7ae427737da8b608c23806eb400782786a1ca2da81b0ea25d150f57bcca6113a", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:557d4f6af58afbeefebb7e87c1cf299b00918df873ab5415171f43bffc5553e6"}, key_hash: "sha256:783880fbd23406e4b6dcc0b72afde372ef0f51c817abdca6708302f7c0a6b91e", last_seen: "2026-12-09"}

	"sha256:7875b3ecabceabaa2601323d16d0d44282ee15c809dd0ff75f353fce018cae8a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:61e6e859906837a9d55737fadabb531e478e99244c496ced4600716bd9fe52c0", epstein_exposed: "sha256:70175ac13b0396f58971a33b0f3ca3057e89b16c019253a07277b3976b00ce3e"}, key_hash: "sha256:7875b3ecabceabaa2601323d16d0d44282ee15c809dd0ff75f353fce018cae8a", last_seen: "2026-12-09"}

	"sha256:78841368c105e54939b7b2295540cbd3a16021753bba43e4e8b8d4c491360b4c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a92e3c21c09a13b402ae4b1d95defaf7a40b7767a6c5d063f43636a92922d27c"}, key_hash: "sha256:78841368c105e54939b7b2295540cbd3a16021753bba43e4e8b8d4c491360b4c", last_seen: "2026-12-09"}

	"sha256:7898a2a590cfc0b5acfd7e63e3d95f0be4ae62e1d461fc029b89b0ec055b74b3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:24f4395454d727df8d3b6d1dc2a3f614a6f8bb25356870518f20ef98b9a43583", epstein_exposed: "sha256:f87ed5798221533bc1559494110e13dcf9b48d934088a767bc0eb41684392590"}, key_hash: "sha256:7898a2a590cfc0b5acfd7e63e3d95f0be4ae62e1d461fc029b89b0ec055b74b3", last_seen: "2026-12-09"}

	"sha256:78ad63079c3273349b33f23790ac75fbce2ec6793dcd7ff13fe476346316b21d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b662c4df8b3a13a3cf15ca334c0d3af78662af8700a2576e99f80595e4cf942c", epstein_exposed: "sha256:0aeab193ebf7ddc73b6ea1e629696ac9d72486c680cc05d4faf3195b787bdb32"}, key_hash: "sha256:78ad63079c3273349b33f23790ac75fbce2ec6793dcd7ff13fe476346316b21d", last_seen: "2026-12-09"}

	"sha256:78bbe64d6339ec1123080ae03f22253a19438e392b173cfb82c149b325dc1c8d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9f3035d3ff2cfd69853a63f561c9cfe0a309e0a6d773734a0389bc0a8d34b67a", epstein_exposed: "sha256:78ff74a47c189ca8a352c6ac9083d4cd51bf1edda1f2a68491d2ccab24835905"}, key_hash: "sha256:78bbe64d6339ec1123080ae03f22253a19438e392b173cfb82c149b325dc1c8d", last_seen: "2026-12-09"}

	"sha256:78c95d49f62601c54bf8cc5e37f0d19fcce52eae1a0b0f46671d3c052f737417": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:291645f510abdc1bb516e89ac0ae9b3fd4552fdc0432f3a0c38544b620034265"}, key_hash: "sha256:78c95d49f62601c54bf8cc5e37f0d19fcce52eae1a0b0f46671d3c052f737417", last_seen: "2026-12-09"}

	"sha256:78f69965cc313297f5d2c1b1548bc59de58a4a67a1aea4ffce3428e3a71975f2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:edb5b30257aa2db62d8a1e9a8fcd447a484598af92e91212cbe17778bd4792a6", epstein_exposed: "sha256:822c893045a9d514cb023d9244f26c6134352143391a1c7738941783b395a739"}, key_hash: "sha256:78f69965cc313297f5d2c1b1548bc59de58a4a67a1aea4ffce3428e3a71975f2", last_seen: "2026-12-09"}

	"sha256:78fc8a4ae0c1b45904a1a492b135208cd3ca3ddc16966f0c8586465473ff1900": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a2dcd752539406dd188d72217ac59dd06c7ba3bfa557350e7f013ae1f95d8f38", epstein_exposed: "sha256:857a20d7b3ea5daa3339a461c110d24175fbc8dfeae0ce4caf61ebad55f8f5be"}, key_hash: "sha256:78fc8a4ae0c1b45904a1a492b135208cd3ca3ddc16966f0c8586465473ff1900", last_seen: "2026-12-09"}

	"sha256:78fdf726cca10e27a272f0634352ae241807c5b288209231e3d2e86d08940fc3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0386949ee122875c45d6b7bddf3d685eef5a393ffc1d4a121993326cb23800c2", epstein_exposed: "sha256:da39b7e9964a3421968a010654f4d9f64ef7fc12ecc190057443145a037c5f8b"}, key_hash: "sha256:78fdf726cca10e27a272f0634352ae241807c5b288209231e3d2e86d08940fc3", last_seen: "2026-12-09"}

	"sha256:7948f5b08faa907b402910900a804be8bff2d067dc100d98de1236329dab4f88": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:7948f5b08faa907b402910900a804be8bff2d067dc100d98de1236329dab4f88", last_seen: "2026-12-09"}

	"sha256:796088f369517733b9fef8652ffc6e309001d48570b05b16a8d2aad148c870eb": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:134c3c8ac95ce37dd76b90ebe77afa7fa998eac29743cf1a59509091b0757b90"}, key_hash: "sha256:796088f369517733b9fef8652ffc6e309001d48570b05b16a8d2aad148c870eb", last_seen: "2026-12-09"}

	"sha256:79835f1e0b30b74e934e97c321214a968c2b8b75a1842f70a165245c0edac022": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b2435c3c4b5179dec9b70dae93756d4d8202beba7e6e1141c7d034ddb0809cd4", epstein_exposed: "sha256:3d6f6060f0a32b7cf828d7c08443fb08c13b9d0f82396354034f2b0186ef177a"}, key_hash: "sha256:79835f1e0b30b74e934e97c321214a968c2b8b75a1842f70a165245c0edac022", last_seen: "2026-12-09"}

	"sha256:798df2983fa7d8c196c7ab59bd4ae0c5dba7b9a7429d5e09e5c7cb5f9068ac90": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f7875c4028fac78642bfa0df40d6b3db7e1b5170d15405f3ec05f139f7a59678", epstein_exposed: "sha256:41a67fbbc8af7986715f6e7bcab7871463818de11162325c2dd196b67f6aa9cd"}, key_hash: "sha256:798df2983fa7d8c196c7ab59bd4ae0c5dba7b9a7429d5e09e5c7cb5f9068ac90", last_seen: "2026-12-09"}

	"sha256:799406bd30c53e87f25f823b5c5845dbd8c78e4eff43fb53a9a8f914c8ae90e9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5be4d702406061fb116f3110eb6440980757996c3cf28617df51bfa4d3cbbf83", epstein_exposed: "sha256:7904e160ded29d002334be38c3dc3464df3f8adfdc4c05ea53242d8d37b09f9d"}, key_hash: "sha256:799406bd30c53e87f25f823b5c5845dbd8c78e4eff43fb53a9a8f914c8ae90e9", last_seen: "2026-12-09"}

	"sha256:799865bb9570b988d7cf806df51ee55f18b240a8eb61f16c192142f7d3738583": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:83081474ca26f899482238f026d4aae02baeca3cbc259780df172b32b10929ab", epstein_exposed: "sha256:474e71c65ae18e299d92699b1113d312c2483fab8ecf62a73846731fa393249b"}, key_hash: "sha256:799865bb9570b988d7cf806df51ee55f18b240a8eb61f16c192142f7d3738583", last_seen: "2026-12-09"}

	"sha256:7a0180fad97052121e02c149fd90af1638c9f0b2c2ecfc824a625ef6aee07aec": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d889909c3799ad0d5eb9a338503c27f5e88c600d4f7180e1c194ab4764987279", epstein_exposed: "sha256:8c9b1b0cd1a309e10c8afbed6479ee24cc4c8819ff3d459dc2315803824a938d"}, key_hash: "sha256:7a0180fad97052121e02c149fd90af1638c9f0b2c2ecfc824a625ef6aee07aec", last_seen: "2026-12-09"}

	"sha256:7a20179396318a72f9a3334c2f4240f90a0aef832bd724a4fa6837f3352e6778": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:507ab1dfe01127a15c7e182f0d0a7301d8167a17a172d54b6aa14b905332afc0", epstein_exposed: "sha256:4c2eb6d4bfdb414223e5046eae8bb002258105a7e766590fc59ccbe23c27d5a3"}, key_hash: "sha256:7a20179396318a72f9a3334c2f4240f90a0aef832bd724a4fa6837f3352e6778", last_seen: "2026-12-09"}

	"sha256:7a3f060d3b17eccd27355ffb6bf4119dac0d532f2e4d92bcd58e4c7aac18ce6d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:2d2caad2062cab4aed8a8ac222433ec533a08c5dcbfd13b4947214c3ad62a6ef"}, key_hash: "sha256:7a3f060d3b17eccd27355ffb6bf4119dac0d532f2e4d92bcd58e4c7aac18ce6d", last_seen: "2026-12-09"}

	"sha256:7a7d51ceb354644d9409428752d50f5f38e5a80ae1a40cbf53b37eb71fe0c6de": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7af90b0f057c556341f509b9e26f0f8d98d394303742f584a7b1e81aa0616b84", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8"}, key_hash: "sha256:7a7d51ceb354644d9409428752d50f5f38e5a80ae1a40cbf53b37eb71fe0c6de", last_seen: "2026-12-09"}

	"sha256:7ae2def41834396bf8d10c050561bf43de5ca69d3ca28fe249deb968869decad": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fe8b17353eb015c72cf060b758ef396045bd206a3fc3b545a62ab637574fa3e0", epstein_exposed: "sha256:9a2d84e4ecd7cb0e17df90970581ecee5df06626aeb04596e0cfb4e77eae6605"}, key_hash: "sha256:7ae2def41834396bf8d10c050561bf43de5ca69d3ca28fe249deb968869decad", last_seen: "2026-12-09"}

	"sha256:7af57be11499b9e409d23127aff0e974bc587ec81bc99658c60bb09a42c051db": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dbe136bc81e321de86cde404334ddbfcce7e4d89e3f7c4a47b0608a1fd7fcd6a", epstein_exposed: "sha256:7fa3ecc33e0ce52b656a4d0ffa0dade660d28d2e30f9e7bef382d39a81ab6c1c"}, key_hash: "sha256:7af57be11499b9e409d23127aff0e974bc587ec81bc99658c60bb09a42c051db", last_seen: "2026-12-09"}

	"sha256:7b139c7abd284c9204aca708221d313ce02e244e0299693a61a54a9742f8a196": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:41e0200f6ee9f7768413dca2c34a1ece1c2fbd090f53c469b2ab5a8f8981119c", epstein_exposed: "sha256:653b1cec82928e830ecbc27dfe6ae8e11a2952dc5a8226001f43f7961403efa5"}, key_hash: "sha256:7b139c7abd284c9204aca708221d313ce02e244e0299693a61a54a9742f8a196", last_seen: "2026-12-09"}

	"sha256:7b36e4151418a8bfb726252a3d8e5655a32faae8562baeb52a28fc0e8bd9593a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:06b8817a99a519464f6eec17729ec9209897f10ab0076893ad69fe4225023318", "doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:9bc6c53046e9a876fd8f1c45fe7ccbe8319ab279c03d10b50af5e38663e220f9"}, key_hash: "sha256:7b36e4151418a8bfb726252a3d8e5655a32faae8562baeb52a28fc0e8bd9593a", last_seen: "2026-12-09"}

	"sha256:7b45a3c9ba6b7ab7ed0ab7df0aba57a044d7a2cd961c0ab41185bd8c76eac04f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7d0195e5adc877bb79909240505db1b27671c290ace348b6ccfdb8feb6cf2f65", epstein_exposed: "sha256:920db87d06241865d6e09cbfb30614f2a3b979b643c1dd2a8450c618fb864e3d"}, key_hash: "sha256:7b45a3c9ba6b7ab7ed0ab7df0aba57a044d7a2cd961c0ab41185bd8c76eac04f", last_seen: "2026-12-09"}

	"sha256:7b506fd42ba8f8a49817383a2265f5a130ee0c87d93d2a053f3ff3b1a3d62c42": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:7b506fd42ba8f8a49817383a2265f5a130ee0c87d93d2a053f3ff3b1a3d62c42", last_seen: "2026-12-09"}

	"sha256:7b9d65a605783ec506c1e0f3021c593bb55b939d1f27987c39bca1d11feae5bd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3f641073955e40fac34f6f0d03f375a75b89a6a3baa5ccbec7b1bdcf51b715a5", epstein_exposed: "sha256:b7251e2113ef28b0e1575d14bab59411901b988f68d33bc0e1251a9f6e33e448"}, key_hash: "sha256:7b9d65a605783ec506c1e0f3021c593bb55b939d1f27987c39bca1d11feae5bd", last_seen: "2026-12-09"}

	"sha256:7ba240b420d3a58ae3f424cc5992dccd51c5fce491ad20d04f6a3e9d2ea1635d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:bdfe351eeffcadf6596c943d88d65ec57db51a2957f627a8e964770c98c57af4"}, key_hash: "sha256:7ba240b420d3a58ae3f424cc5992dccd51c5fce491ad20d04f6a3e9d2ea1635d", last_seen: "2026-12-09"}

	"sha256:7bf5212682a5d3de31f51dd86e2132510ce1ff122953276c020f74d7fa45e6bc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1437204a2b4c20bb59a05a8a24b90f854fcb6dd423add1807223efd2cbb759c", epstein_exposed: "sha256:c7d2dbaa13ef1cf9c261f8dc6d4de685e8965a6bfc094354d37abd86dd15e489"}, key_hash: "sha256:7bf5212682a5d3de31f51dd86e2132510ce1ff122953276c020f74d7fa45e6bc", last_seen: "2026-12-09"}

	"sha256:7bfebdd71c39952a304297a900092a885bb4cee052a953214d6be81b73267537": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b4889ccc8bccc5fc1ed7498c6ad51805d1516bc0164a9ebf3ead31649a46fa3c", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:57a310c0efd6b543dd3ac77d96e449d903bfac24223b1dc3acfbd1557ba2ec83"}, key_hash: "sha256:7bfebdd71c39952a304297a900092a885bb4cee052a953214d6be81b73267537", last_seen: "2026-12-09"}

	"sha256:7c0134702fb7beeb7d2723bb0726d792b7fd85012257073270e062dd025e39f7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:368a77a948b8bfc82451364ea7fff878d76b8a2f612c5d1e2a453d576aa63cd6", epstein_exposed: "sha256:00cfb6a6af0c413f2f1ca7253c364ea8700d673925eb8ebcec2426d9571a296e"}, key_hash: "sha256:7c0134702fb7beeb7d2723bb0726d792b7fd85012257073270e062dd025e39f7", last_seen: "2026-12-09"}

	"sha256:7c34de619362fe8ddacdaa5364808ca0ba3bc6d584a47db7dea4cc4a476d6d54": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59c90b96a3d73f125df00881aa544c1f2c5975e6785eaa1815ba8bee1223ab6e", epstein_exposed: "sha256:054883fc0efafc48aad8915f36f6c81e15894df5e73951467604031fc54aa7a6"}, key_hash: "sha256:7c34de619362fe8ddacdaa5364808ca0ba3bc6d584a47db7dea4cc4a476d6d54", last_seen: "2026-12-09"}

	"sha256:7c6137647755e2dcf0df67f661ea3bd2cb5734339adff2f5b016c87751452ed8": {status: "rejected", reason: "spelling variant of paul_barrett", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e8efa8ae715f7dcae900368463bfae35a4aa09e9b9a309b1ad5ce5332bd8b518"}, key_hash: "sha256:7c6137647755e2dcf0df67f661ea3bd2cb5734339adff2f5b016c87751452ed8", possible_duplicate_of: "sha256:5386fe379a710e4bcc6eeb836f93bcb7561b0b6e321248279fa2055f787e7e95", last_seen: "2026-12-09"}

	"sha256:7c7f39c502f821ac1dca8ac3fd5b9d22c0c582c6943f24ede399358092b9a17e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2c04cd2d26ceffe79d85a64161694f93e4d63caa341f889fcd5ee06781ee43ae", epstein_exposed: "sha256:12c0752b5d465e2a3b9304d7f1eaa92e92f98b3e3a03124904f8ed731f5e097c"}, key_hash: "sha256:7c7f39c502f821ac1dca8ac3fd5b9d22c0c582c6943f24ede399358092b9a17e", last_seen: "2026-12-09"}

	"sha256:7c80ddf3368a27400b0069db73b65fe53b4c396c7220a8a57127fa43c7b72106": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:d618da244b7117916ef6547f4a1f027702a679948fd29d5234468ba74f9199b4"}, key_hash: "sha256:7c80ddf3368a27400b0069db73b65fe53b4c396c7220a8a57127fa43c7b72106", last_seen: "2026-12-09"}

	"sha256:7c88d6d4b657f206ddb7422657c44553250d4e0f4cdb24b798950c95c1e79d0b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c2f66e5c6e606d589f5f679c156b36522c2fb5f8b99e54c4854839c291285838", epstein_exposed: "sha256:655a3347ac15a2108f707ea7b3e764d1ccc1dc2a37125b841a3548166f583745"}, key_hash: "sha256:7c88d6d4b657f206ddb7422657c44553250d4e0f4cdb24b798950c95c1e79d0b", last_seen: "2026-12-09"}

	"sha256:7c91ee4b1e7b631b138ee55fa0f1bcc73ffbb01d6cc06a97d788b9fb869bc9a4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:dcbb63b8db03e23c754b478d7e7b9735c2f272124d45338fa6af579494e7ae41"}, key_hash: "sha256:7c91ee4b1e7b631b138ee55fa0f1bcc73ffbb01d6cc06a97d788b9fb869bc9a4", last_seen: "2026-12-09"}

	"sha256:7cc2fe7e247fd0d14e11513f7950a0247d9ac55531827b0eeee5b6971871f7a5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:189064b44acf7713b24177d75f79eaa60ef25ffb3bd8a50ee8881ad7a35d3a1a", epstein_exposed: "sha256:6c3afc7d1d33b7813ed27a82a7a7cd2fc4d5eec44e26c0af2e4c33eed0b39a46"}, key_hash: "sha256:7cc2fe7e247fd0d14e11513f7950a0247d9ac55531827b0eeee5b6971871f7a5", last_seen: "2026-12-09"}

	"sha256:7cc3926de18d476cefb8b60c7b91e90e4e2246d853f39bc64be7a319f0b8d9f3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9ff13e700f14d4c2b13c74f343a557aec3675647b33541d3af996d7165bcf1c6"}, key_hash: "sha256:7cc3926de18d476cefb8b60c7b91e90e4e2246d853f39bc64be7a319f0b8d9f3", last_seen: "2026-12-09"}

	"sha256:7cf429813fdecb05232b7086dd5189cccdf676a50051a67944891083fd58773b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:65505ed414c8658e50544433a418b8d9c9bc3c1f5c8c25901d56dceb31c667f2"}, key_hash: "sha256:7cf429813fdecb05232b7086dd5189cccdf676a50051a67944891083fd58773b", last_seen: "2026-12-09"}

	"sha256:7d450a56dfebcb9c0777aea7e3b9018bc7af7efdbf5a31113f842ccadb62b368": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:7d450a56dfebcb9c0777aea7e3b9018bc7af7efdbf5a31113f842ccadb62b368", last_seen: "2026-12-09"}

	"sha256:7d6b5334198ea6bbd3efa418cdbeb1c7cb16f98412dd85834e9adc82f081eb18": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:7d6b5334198ea6bbd3efa418cdbeb1c7cb16f98412dd85834e9adc82f081eb18", last_seen: "2026-12-09"}

	"sha256:7db83c56383bd70d49214dbaf7e93048ccfeb2bf6b626855714745b05316a100": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:786ea42cf7c807a2b851027cafe566902de4db2a24fec0b33fe52e386a3e67de", epstein_exposed: "sha256:328f330f4ec13cd55889f802032fc44bc8fa5036bd94646f5c7a58db94f4d808"}, key_hash: "sha256:7db83c56383bd70d49214dbaf7e93048ccfeb2bf6b626855714745b05316a100", last_seen: "2026-12-09"}

	"sha256:7deb8eafeb7b910fefd91c705330244af9f02b014bb65a64c7b33fe729d51b2e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d1d08eaba2cc4beb51ddf473e50f1496ab35019cb9f7b324d022f5723eb3559b"}, key_hash: "sha256:7deb8eafeb7b910fefd91c705330244af9f02b014bb65a64c7b33fe729d51b2e", last_seen: "2026-12-09"}

	"sha256:7debf2f45d3fbbeaa51d326221700fd9c7cee9c3ad5f33c6122cb18d7a9fd4c0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0b26ea4772728c16c670034937b4b4f59bf508f8ca5f0a262f0b1dd70da32bc4", epstein_exposed: "sha256:81ae2c8dff9b065de03efcf7a70582e0e18db0df2d9ec4398e15b49dd920193e"}, key_hash: "sha256:7debf2f45d3fbbeaa51d326221700fd9c7cee9c3ad5f33c6122cb18d7a9fd4c0", last_seen: "2026-12-09"}

	"sha256:7df4d072941641bdc6cda60e9fbcf3250c72e6585ea0e95b6f077275eb3d552d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:32200f96dbf6906615bd601cf3c8ccf9aa3beffb9b2e94434fdb2909c8b8451d"}, key_hash: "sha256:7df4d072941641bdc6cda60e9fbcf3250c72e6585ea0e95b6f077275eb3d552d", last_seen: "2026-12-09"}

	"sha256:7e555467f9e59d5b1ad890a203da5d82ac7fbb11709a62bb1f1517656056fd2c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:dbeee8faab177b5adcb5c8a47ff03a84fadb2818233283e9445bd1b631b71f41"}, key_hash: "sha256:7e555467f9e59d5b1ad890a203da5d82ac7fbb11709a62bb1f1517656056fd2c", last_seen: "2026-12-09"}

	"sha256:7e5f76f679af5619939812f9c745f59d829205c73f32e526626364722d553d8d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:cba5b6d7b1052741c7b79bfa41e2cd9f372d5990d47ea19f16a46880340525ff", epstein_exposed: "sha256:ac69d5f34519efa867cee10d12a7c0b98f3ec3e1f1e5fcff269469e7940d7697"}, key_hash: "sha256:7e5f76f679af5619939812f9c745f59d829205c73f32e526626364722d553d8d", last_seen: "2026-12-09"}

	"sha256:7e619d37d58742fe2798ce5fa8f4155330206e1c6804610b93f17e3f4aed6503": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:98e7d2154ec1328e4e8eb1932af954f5d24e75b3422ea8be78eecf266c9ac4e2"}, key_hash: "sha256:7e619d37d58742fe2798ce5fa8f4155330206e1c6804610b93f17e3f4aed6503", last_seen: "2026-12-09"}

	"sha256:7e66a6bc2a99a9cbe861ff6220d3dfeadef7235dc53e4ff614d9c6ead112b0a7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dd9704789412f8a7d8bf1bff5236a71084e539a8153368d3bfbb5748c28a5eda", epstein_exposed: "sha256:8be5a0922a7a17c9274d47efc1aaf188d2c8abc671456eb3810f10f3bd219653"}, key_hash: "sha256:7e66a6bc2a99a9cbe861ff6220d3dfeadef7235dc53e4ff614d9c6ead112b0a7", last_seen: "2026-12-09"}

	"sha256:7ea4812c6361613624ecbbea4ff46eb5ee8b3ec58b8504ad81be26b0dd3aa577": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f36b1cb26362cd54a068999839d322ce7e28bb589fc76b23f825e8d154ed078d", epstein_exposed: "sha256:9de53e356fb43a743517c3a2fbca6fe85a86b71190633e84cd3ee2244ecb42dc"}, key_hash: "sha256:7ea4812c6361613624ecbbea4ff46eb5ee8b3ec58b8504ad81be26b0dd3aa577", last_seen: "2026-12-09"}

	"sha256:7ec86afedefeffad92a3daf4990893d86de45cad15730e131900e8559b57cc74": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d9c38c7a849224668348176c00d72e1fb7a4ae801bab7409061cde86d937629b"}, key_hash: "sha256:7ec86afedefeffad92a3daf4990893d86de45cad15730e131900e8559b57cc74", last_seen: "2026-12-09"}

	"sha256:7ece884d995b2a740c3ae5cdff1a36288733c27fc9408d1f00bdb2da7dc8a8a1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b69e445e4ddc7f39980ed4d4f22064373d0fccc041f2d475ebb73f4ebfa30df", epstein_exposed: "sha256:48e9afcaf04ddd9247a12c0a588d77f77b684e88c407c9b54b88169d4bb9add8"}, key_hash: "sha256:7ece884d995b2a740c3ae5cdff1a36288733c27fc9408d1f00bdb2da7dc8a8a1", last_seen: "2026-12-09"}

	"sha256:7ee0ff8f726bfd38c84e523b156d78e86232009caad27649737c2384c9b115a9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:87f66bf3af3a1173fb2f059620b24ce6d5c4a0665748a77f034c28a074f55617"}, key_hash: "sha256:7ee0ff8f726bfd38c84e523b156d78e86232009caad27649737c2384c9b115a9", last_seen: "2026-12-09"}

	"sha256:7f06e3685c0b39ccc6d17d14544278fa8dd2d18490748cf90d22784319979414": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0afa8daacd6853caa93d0c3c15a860e8cf87452fca6611fe1a412e03f980a0bb", epstein_exposed: "sha256:0618be293d9acd7adc956e926e201018c78e18a170df49f281debdcc5a6af405"}, key_hash: "sha256:7f06e3685c0b39ccc6d17d14544278fa8dd2d18490748cf90d22784319979414", last_seen: "2026-12-09"}

	"sha256:7f073e4bb20dcd3a2eee86a92839ef8cbdd2486c43c7cbe7f8511442e978d07f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f438c665157c0b89b52e1355c9f20fe9556973db3c8a2e52ae80e1c0265c01b2"}, key_hash: "sha256:7f073e4bb20dcd3a2eee86a92839ef8cbdd2486c43c7cbe7f8511442e978d07f", last_seen: "2026-12-09"}

	"sha256:7f488697b848fa7ed524f31ec4344795650b04ab1941867e0b8c979c2d89547b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:218018f5fc755f393113f663e9341c2ae9aaeb16810efddbec54079cd3ebe6af", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:49fefeb0177fd1d8f1b7969e4f37e8a9e6892ee0d959589df91fb52a876eba52"}, key_hash: "sha256:7f488697b848fa7ed524f31ec4344795650b04ab1941867e0b8c979c2d89547b", last_seen: "2026-12-09"}

	"sha256:7f4b1577d324a4984a0dcfb775337d8632f3dff6ef7687524165f631dac35fa0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:42e908b4d61572edfd46167b8f6f1903b08b82fd3f08cf1a58bc4467e0bced22", epstein_exposed: "sha256:be66e14670491885102eec65fb2c8819f1ed3553b7f77340c1d49bf372749735"}, key_hash: "sha256:7f4b1577d324a4984a0dcfb775337d8632f3dff6ef7687524165f631dac35fa0", last_seen: "2026-12-09"}

	"sha256:7f7c7678bf7ba93a9853075c251b65894bfe2e41bc5dc271dc5e80334732a1d7": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:7f7c7678bf7ba93a9853075c251b65894bfe2e41bc5dc271dc5e80334732a1d7", last_seen: "2026-12-10"}

	"sha256:7f8111c501a68f80484eec95c410459766f4aaf91ac05b8d51d7c94ef993dc57": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:faa1c7df304c467ce4b6de86625b9f635782ee24b45dc690411a4db425971550"}, key_hash: "sha256:7f8111c501a68f80484eec95c410459766f4aaf91ac05b8d51d7c94ef993dc57", last_seen: "2026-12-09"}

	"sha256:7f8f187e77f03f592a7a9fff29874f569ef0d1f8557938f54f9cce1b0c4cf1d2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7f0fc6c2c8196c9f252f87c6611140013a1dea2ef6cacf2f99854311c3f100db"}, key_hash: "sha256:7f8f187e77f03f592a7a9fff29874f569ef0d1f8557938f54f9cce1b0c4cf1d2", last_seen: "2026-12-09"}

	"sha256:7fae7bd5af70f170534624e2b470d755147e977e2831ebdb15dba7e5175b34aa": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:c32f30c531449914ee628a12557fdda143c62c9844a1492ffe5948fcc5c26056"}, key_hash: "sha256:7fae7bd5af70f170534624e2b470d755147e977e2831ebdb15dba7e5175b34aa", last_seen: "2026-12-09"}

	"sha256:7fe45a5b20e28dbb55070c1893054a9cc0bb5e82044f01e4c32498dbae42a472": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f0b55448f04824cced9699686ef80730d5ebc18edb6db887df59c913eda0164e", epstein_exposed: "sha256:205c1f9d8e111bac0ce17379709e1d34b2df5ce91448aed01418b4dae6b6772a"}, key_hash: "sha256:7fe45a5b20e28dbb55070c1893054a9cc0bb5e82044f01e4c32498dbae42a472", last_seen: "2026-12-09"}

	"sha256:801ec882fb4b9f203291f7246f48ee6ec49e15c9b70c55442a7ca255a56946b7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2e37dae6a449ab2dcb2e03a64e12c970ed3fc6f33ac18d9fefeb8d30f7ecdcd0"}, key_hash: "sha256:801ec882fb4b9f203291f7246f48ee6ec49e15c9b70c55442a7ca255a56946b7", last_seen: "2026-12-09"}

	"sha256:807f5a137d9946fb6090536c16464ebbb24c05810013727c53b4cfa56e4d3aec": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1e36b5c82fb7d2a7584cd7d315354fd6a673fb41dd2c0c2cff7bd8efaa96b080"}, key_hash: "sha256:807f5a137d9946fb6090536c16464ebbb24c05810013727c53b4cfa56e4d3aec", last_seen: "2026-12-09"}

	"sha256:812ffa4d2481a4744693d7ca028d6eca683cca96c4bbf2b498070f6ec90ab45f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:89f9ae33daff94c965aee3dda22a590abe8c0fdf03cc7fe45c9ef040f3c2f062", epstein_exposed: "sha256:a53584be5fb69dca994d5c361813d119461b003d552c8a645942ff9f60d21fb7"}, key_hash: "sha256:812ffa4d2481a4744693d7ca028d6eca683cca96c4bbf2b498070f6ec90ab45f", last_seen: "2026-12-09"}

	"sha256:81ae60913adc8accbadfd9ef6faeaf1f867d256ce52e6104c884f5c773f58e18": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:14cf2d66cd293f8e142cf5cd0a747a3a9a99b47bc4db7e20716b1b6f402810c9"}, key_hash: "sha256:81ae60913adc8accbadfd9ef6faeaf1f867d256ce52e6104c884f5c773f58e18", last_seen: "2026-12-09"}

	"sha256:81be77d99f2cb293044feebe110ba791871089afddebf8e9b4d17ee4a78a83ed": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3acad1737af9b025bca4adbbd88fcf498933b564ce461e983de6177ceba161b3"}, key_hash: "sha256:81be77d99f2cb293044feebe110ba791871089afddebf8e9b4d17ee4a78a83ed", last_seen: "2026-12-09"}

	"sha256:81d59225a475ae51e53a61a3bb4e4a42e487d2b4cf936f0d988e2656b7911b71": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c5c75155866b0438a7267785c3ae3818d1aec054a643d7bca01242ec8d706ae6", epstein_exposed: "sha256:44884f538f318370ed394e6548a85a9190148d9387477f0921117562588d9c2b"}, key_hash: "sha256:81d59225a475ae51e53a61a3bb4e4a42e487d2b4cf936f0d988e2656b7911b71", last_seen: "2026-12-09"}

	"sha256:81de0f41d3b72b9d31524b117f6415dc140206beb3b0e5bb693e9fb31e733819": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3577a7cfe314cafa2a8c0cf2c96b982df0eb9e3721c422566dd42acb1ef6c577", epstein_exposed: "sha256:a3a6108451819e9e822338e759a6d8fecf8c33d55cac1c0043ef284d5ddee33a"}, key_hash: "sha256:81de0f41d3b72b9d31524b117f6415dc140206beb3b0e5bb693e9fb31e733819", last_seen: "2026-12-09"}

	"sha256:81f42217bcb51e4296452fed62ea109cbf3f453bed3a6a4a349775cac8a7c106": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e4e394ad12c0350d9a80d84c6cbae01d792b2633e556bb016bdec1ba54f058b3", "doc:house_oversight": "sha256:2e93823faa8bc28b1901f65d05c3fdfe8308b1bc4d20e4d719488077b93ef861", epstein_exposed: "sha256:3c297ac0df217d4576a587a5f882492d5247f1377f6540dd545e752fb36b0f07"}, key_hash: "sha256:81f42217bcb51e4296452fed62ea109cbf3f453bed3a6a4a349775cac8a7c106", last_seen: "2026-12-09"}

	"sha256:81fc124793ee8de2e8b7756426637259c299cd3e703445242086c2949a2df873": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dad8585406cbcb5b9fd0cdde0b540b7ff9abe81ebdb9d44d3425787529e51571", epstein_exposed: "sha256:6267ea54d07ec7ecca0ce5ce32b9a0e94b8feda3f00c8a350fdb29a3f3deb051"}, key_hash: "sha256:81fc124793ee8de2e8b7756426637259c299cd3e703445242086c2949a2df873", last_seen: "2026-12-09"}

	"sha256:821dda9ee3b34e9dd0865ca1700adf875be01cb8f1eeecf5c2a45ca386c4cd84": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4663dfd18460642c82f9ff4f5b10b70fa5b4eaded2afad34d644a7c61a4d594b", epstein_exposed: "sha256:a215b82819388225de75ac8b85827dc3e1daa6b272228cbd1f72500dbef130c4"}, key_hash: "sha256:821dda9ee3b34e9dd0865ca1700adf875be01cb8f1eeecf5c2a45ca386c4cd84", last_seen: "2026-12-09"}

	"sha256:8231adb69ded784adf779390cba9e915b879fbbfbab0a5bc5e10022b8ea22ee4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8d8f9b4198b54b5e8ce43b62fada53f5ac05f5905cab5847b9d1acc0e3e7db0b", epstein_exposed: "sha256:add5e84681a09fefd10f66094861e1d57c1d0ca2b9d94332f997f949b73ece62"}, key_hash: "sha256:8231adb69ded784adf779390cba9e915b879fbbfbab0a5bc5e10022b8ea22ee4", last_seen: "2026-12-09"}

	"sha256:82421d60caf131b9ac20ca6f7e79fde981a8077072fdc736d0125f2e30a5529c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ddd4cf6e510db2f7355dc6581435fa792bc4328a3d282e3952dfb97b071e83a4", epstein_exposed: "sha256:b521f45fabcd8764b38de5a507330afccf66c99fe7acc3074b37050882a0d681"}, key_hash: "sha256:82421d60caf131b9ac20ca6f7e79fde981a8077072fdc736d0125f2e30a5529c", last_seen: "2026-12-09"}

	"sha256:826b90c00f90d407506d383b8379f4071dbe9bf3e47ee208094bf145b57f7d63": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:826b90c00f90d407506d383b8379f4071dbe9bf3e47ee208094bf145b57f7d63", last_seen: "2026-12-09"}

	"sha256:827d95e2cff1e7d0699b500f1f4e481f787c5147f52fbcb19f35370e579ee5b1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:472e7c05119a8204b2175fa46db79f4730e46df1747ffa9c5bb33661e7a0b09c", epstein_exposed: "sha256:cb6d34fa07e3b865b7e3c8689ce1238ec4f44f73c5a8164991e6a5213d4cfb99"}, key_hash: "sha256:827d95e2cff1e7d0699b500f1f4e481f787c5147f52fbcb19f35370e579ee5b1", last_seen: "2026-12-09"}

	"sha256:82808780a5f696f7a444b48d6300037e2c4910d9ad1ae4dd7be3abff34313e58": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fceb3b6da5c63f3abf7bf1da303f8e50197907cede4e6b9ef472eb597b472674"}, key_hash: "sha256:82808780a5f696f7a444b48d6300037e2c4910d9ad1ae4dd7be3abff34313e58", last_seen: "2026-12-09"}

	"sha256:8283fd25d76fd6f375673e1b067811f5a2749b2c82029746c2ff2cf2b202ec64": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:7fb91fedcdd68df4f7e5a8da089559a712fad77fb77a87a761323eb8d789c14d"}, key_hash: "sha256:8283fd25d76fd6f375673e1b067811f5a2749b2c82029746c2ff2cf2b202ec64", last_seen: "2026-12-09"}

	"sha256:82b231212cbc46b19cd90e850bbb39ee003bb606564ef37d046c84ef59b6e852": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0c0ec40f37fa2c7d8f7f79c8e542a7c5f1b8ada3abe80b0b8ab8fda95c7b00db", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:308c4403f6b1ca6bf73685ad38acd47f185a52fa3f13cbb07203f4ce2475bdd9"}, key_hash: "sha256:82b231212cbc46b19cd90e850bbb39ee003bb606564ef37d046c84ef59b6e852", last_seen: "2026-12-09"}

	"sha256:82b8b71b73f81f868a7f319d7b8ac5c2796d39b545965e51494ca28cc0108c16": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:87a4666f0f11a50435345f5e4a0524405af85444609155f842ea65eb2f11258f", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:fd613e09e03277dde8c8bc979a8318589de5b0bade94a05528338165d2c3f10d"}, key_hash: "sha256:82b8b71b73f81f868a7f319d7b8ac5c2796d39b545965e51494ca28cc0108c16", last_seen: "2026-12-09"}

	"sha256:83060158c2cacd83149215fbd7fbac425e70508505a701ec531db17db8b15caf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:52da172b0cc73bf492a531a6570a8a7d36878668436094bceac7c859b4fe371f"}, key_hash: "sha256:83060158c2cacd83149215fbd7fbac425e70508505a701ec531db17db8b15caf", last_seen: "2026-12-09"}

	"sha256:839bb6da464d7f32dea8f45aa8a13d97807a4ba3771f81aa8c44f5d9c6a91783": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:adcf167c4ae42580c803a761aa8005eb1698dc43932eab4d74315ce6fd3ad1ba", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:d682f15d08662d7dc37e8b82bb2c51a8d8580b29b1b55eb6ce86d514b14cf1a0"}, key_hash: "sha256:839bb6da464d7f32dea8f45aa8a13d97807a4ba3771f81aa8c44f5d9c6a91783", last_seen: "2026-12-09"}

	"sha256:83c34dd3a2513bc6c07a566767f9dfe49d19a131dfa44b876010b55271cc9c7a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ed8d6b7d00dd4e7b6bf773a22fd00594356dd19ab2377db60c2373dbce20af10", epstein_exposed: "sha256:5ae177b7c51549a43cdb411882cfed9270049ac169a62ec3aef2783bb9521822"}, key_hash: "sha256:83c34dd3a2513bc6c07a566767f9dfe49d19a131dfa44b876010b55271cc9c7a", last_seen: "2026-12-09"}

	"sha256:840ad3e998c6181f2833ac3de5e8b732a1f030442a89ec6cfd686144d89a6058": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1418b334a647c6984649a26efd62dfaf1307a18647cbd7ecdcf95b47d0e6e477", epstein_exposed: "sha256:7b62c9b400523599bd55985be44a41193b9beba6bb780687e3ed732502988151"}, key_hash: "sha256:840ad3e998c6181f2833ac3de5e8b732a1f030442a89ec6cfd686144d89a6058", last_seen: "2026-12-09"}

	"sha256:842eb2c6ac4997f4307eca135c447b4b125135a75a41fee1ecc17adf9ce47cb7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c1921f220bde1c5a01f3b06b806022850a7905e51fe384111fbe3ff6230663ad", epstein_exposed: "sha256:c08491e63bcfd42b0dfc60744fe06b809ddb9a60600c01583356459b2b25f98b"}, key_hash: "sha256:842eb2c6ac4997f4307eca135c447b4b125135a75a41fee1ecc17adf9ce47cb7", last_seen: "2026-12-09"}

	"sha256:8491d9ea0fcc235565e0b0a6c2c1ddca9ad832d3273b5462306e8e56b4bad90c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b8d27df79ab92c2db27cc90fd642993f13753ec4fdca5887642efe1c20554ec5", epstein_exposed: "sha256:25eaff8680a84d9eb7a427b3519688eebe94c6aa79558cc157269233cd1799e1"}, key_hash: "sha256:8491d9ea0fcc235565e0b0a6c2c1ddca9ad832d3273b5462306e8e56b4bad90c", last_seen: "2026-12-09"}

	"sha256:84a49d8e896c3792f416981cabe3137fe2a3c0fedc4fc83b04b3ddb28c25c95d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ae19830511037e597b31d7d1c544016f3078d2fad9f246e4df305bd7f37256c5", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:fb2084763a618279491677783f09add9f8353e7cc86bac9f2aad56ba9ecc7d67"}, key_hash: "sha256:84a49d8e896c3792f416981cabe3137fe2a3c0fedc4fc83b04b3ddb28c25c95d", last_seen: "2026-12-09"}

	"sha256:84a5b620b12f1e3685d5441d2dbeb8bd8e8455be0d8dd090523ae90a8949f91b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:01626f4bda94db3b53d780be48a45b77883b929762469b863ae519b01bec3691"}, key_hash: "sha256:84a5b620b12f1e3685d5441d2dbeb8bd8e8455be0d8dd090523ae90a8949f91b", last_seen: "2026-12-09"}

	"sha256:84ae1b713bcc3832dc7114d753531ef6d71c7633af972fb42c17fb449362f29a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:7717d9325df801703a28ca4a5cf18d9c75cea74712b5bf293761f46b7d50d04c"}, key_hash: "sha256:84ae1b713bcc3832dc7114d753531ef6d71c7633af972fb42c17fb449362f29a", last_seen: "2026-12-09"}

	"sha256:84b074ffc76f902bd7ef708ecef3aa21386f9aa93b2672cba38f7c7ec937d70e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b43647b95de0a3c2e041d20a575ab8ec0953a2533ee372445c2088cd09b62d6", epstein_exposed: "sha256:5ece1945d724f4959a14b1b8cc3cdfbfec889509747c62a74aae12c2eb75890d"}, key_hash: "sha256:84b074ffc76f902bd7ef708ecef3aa21386f9aa93b2672cba38f7c7ec937d70e", last_seen: "2026-12-09"}

	"sha256:84e59dac23ed0d25b3b6f65041e52c8ced27ca34b5c035ff46ba86b651efa599": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:f23f0c3315ecc891b4861af564b21eb27e3808f536f84b42c76a6b948b0a3ef5"}, key_hash: "sha256:84e59dac23ed0d25b3b6f65041e52c8ced27ca34b5c035ff46ba86b651efa599", last_seen: "2026-12-09"}

	"sha256:84eeff822348c2bdc0b5497e332365053d0d7f55fd043c87961f20671df353f4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9f52036de71a5271b73bba9de2fb60f3b38b5d5277d77d40256aba9c6c90beba", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:025ddaf9ee38ec2e42d09cf75901fc60a222af3e3bfd806ff69bd554c9adfcdb"}, key_hash: "sha256:84eeff822348c2bdc0b5497e332365053d0d7f55fd043c87961f20671df353f4", kept_apart_from: ["sha256:a0edab8f0cec99b7464e1f69cda747f6daf6be79c77b5ba3dd6817adbab12160"], last_seen: "2026-12-09"}

	"sha256:851adae99cee4b217ad8295b208ba1d418136a7b83c0d01bbfe1beb74edc1a75": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:52d1b9d4ed3f5d7abd152709b2aef252b4e4d6d6ecbf1cc6e96947c6e9df6d5a", epstein_exposed: "sha256:b0e46c0f0b0d834ef937ce6138102db935976b9ef3968a5202f2a9c460fc0f92"}, key_hash: "sha256:851adae99cee4b217ad8295b208ba1d418136a7b83c0d01bbfe1beb74edc1a75", last_seen: "2026-12-09"}

	"sha256:8554234a5cb61d42c29b7d6279fd836b1d4ba2fa6fa78cbf04b857ce9a9986b4": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:8554234a5cb61d42c29b7d6279fd836b1d4ba2fa6fa78cbf04b857ce9a9986b4", last_seen: "2026-12-09"}

	"sha256:85aba8ad0f3d2805c0623955e5bea75f8d9bd643261743e854fb2475b3f04570": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4028ae12576ed6d17c8fd53a0039c1e75d864518a4515b97368fc452ec24492d", epstein_exposed: "sha256:8a7f70ca28b9a5aaab687563c7dc13268b1dd5ab7c1538e5773ff2dc0032ef31"}, key_hash: "sha256:85aba8ad0f3d2805c0623955e5bea75f8d9bd643261743e854fb2475b3f04570", last_seen: "2026-12-09"}

	"sha256:85dfc50259caf9c87493476ef69bb3f1ca73bc244807287f42ee53b5602636bb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8ac49da12943a5d6d5bfa05b731f6c475032434bdbe1e4b075c29cb55e45a1f5", epstein_exposed: "sha256:f867fd5ed629cf1d22a5939291a4b14e76e5c063614b907bbbaed69b2a2ca9df"}, key_hash: "sha256:85dfc50259caf9c87493476ef69bb3f1ca73bc244807287f42ee53b5602636bb", last_seen: "2026-12-09"}

	"sha256:864df38de38df3b8aec837d1a13d8f5805599d0e6b5ba3f9717b0f10f53e0e06": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:864df38de38df3b8aec837d1a13d8f5805599d0e6b5ba3f9717b0f10f53e0e06", last_seen: "2026-12-09"}

	"sha256:865d39a20b75042258c3cca173873ba221129bac7a4bb96de49f88b0c12fcfe0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a000cd81c62b19894629a12aa06e80264c03231882ee9e42812d4676f54a2c62", "doc:house_oversight": "sha256:73d748da8a0ae3079acd337d65877c765d8f953a40344f1dbae763248bb86641", epstein_exposed: "sha256:2ed5e70153c2989537f153dcceac6c64fda31f58c068f0e9432533260a7d3502"}, key_hash: "sha256:865d39a20b75042258c3cca173873ba221129bac7a4bb96de49f88b0c12fcfe0", last_seen: "2026-12-09"}

	"sha256:86a11a6c813a72255c5116637217f8a07c8deac3161c42e6c7ca5675a29b7170": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fea0f955de68dbb71338392d8cc4e3d3390a43541cdd5568b126894d21e21767", epstein_exposed: "sha256:49aaf66c1491e3aaeaa3454b6e91bb4d4f6ad4cf86a39021c317a8ca887d524c"}, key_hash: "sha256:86a11a6c813a72255c5116637217f8a07c8deac3161c42e6c7ca5675a29b7170", last_seen: "2026-12-09"}

	"sha256:86dc79fff9c794a79fd31537fe430e35a8dfa5f86cbc5bc545edd3634c56f297": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c9a08fdb69bdcc1d13b6f5adcdb6ba2b44c38294363be8135dfa9821e5230ff9", epstein_exposed: "sha256:7f7e6c014924f274480cb007da62806893ea79dd3b1a7ab89746aad5d689d8ef"}, key_hash: "sha256:86dc79fff9c794a79fd31537fe430e35a8dfa5f86cbc5bc545edd3634c56f297", last_seen: "2026-12-09"}

	"sha256:8740a6ea2e0b8518899b128511dd60a87154ffe12d0dda3af0b2c0a17f96aee6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e3395c6e0209b9fac24d06cd407d1a9fdd6fc4d1b65ddb0957390c960426ae84", epstein_exposed: "sha256:da0217f3df3633cebae875eb875a2487f4ea0337efe17356f8fd30aa9dd3fabb"}, key_hash: "sha256:8740a6ea2e0b8518899b128511dd60a87154ffe12d0dda3af0b2c0a17f96aee6", last_seen: "2026-12-09"}

	"sha256:875fb09e45a3cf5e98a7adb7f60e06fe8017f7725f46fe54d2ad639cd73618cb": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:49fbed0990eb9e454bcda169b82dfec06d434c32480e8957793f88ebd35d7c91"}, key_hash: "sha256:875fb09e45a3cf5e98a7adb7f60e06fe8017f7725f46fe54d2ad639cd73618cb", last_seen: "2026-12-09"}

	"sha256:87677ad47bbc2a60745bb7179997d3016fa37e177d0c5d59a762b03612b3bf25": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:842afb3744461810f0ca106cb5f14d4e752fb2eb0c756322d82e11348b93fa0f"}, key_hash: "sha256:87677ad47bbc2a60745bb7179997d3016fa37e177d0c5d59a762b03612b3bf25", last_seen: "2026-12-09"}

	"sha256:878ac2f134547b651b4d5138e5cf5df1b32c9f39e5a8616e9ae63d8ddd092fdb": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b8b62e2d34293d14feaee6dac456aa012ebb1c5400f205df06e8ed57595b4129"}, key_hash: "sha256:878ac2f134547b651b4d5138e5cf5df1b32c9f39e5a8616e9ae63d8ddd092fdb", last_seen: "2026-12-09"}

	"sha256:8796deb9468f18e0ba76ec8a2e0b31d3bd18b15ca4295c3726f222af8ada4286": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:8796deb9468f18e0ba76ec8a2e0b31d3bd18b15ca4295c3726f222af8ada4286", last_seen: "2026-12-10"}

	"sha256:87d76060f9b1b8dd8d906508d0bf5b420f24a15d3d4f24e6e430ab13bf415f20": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:edc8048435290283354f4be0f44e529c7f98c172c64f4a65dc4379131171a6af"}, key_hash: "sha256:87d76060f9b1b8dd8d906508d0bf5b420f24a15d3d4f24e6e430ab13bf415f20", last_seen: "2026-12-09"}

	"sha256:87e71842e1242c72f62a8f779751a5b1ac1c0c53a15ccd3224d50ff336b10a26": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d37f0d9ba1405b8d71f647ea04661543f0ab4e71d8a7280380b0d30194095610", epstein_exposed: "sha256:aab363b323be61a40277755252b2e4877e8b98e3855cdf8de8875c802e7ff3eb"}, key_hash: "sha256:87e71842e1242c72f62a8f779751a5b1ac1c0c53a15ccd3224d50ff336b10a26", last_seen: "2026-12-09"}

	"sha256:8800dafb8709785e0395e3f1a16ad0076e0db081e768f4f633a2dd6881f0a712": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c414ce08f67f2b458249a5026c8a5758176594a4d5deb83d78596006490d8e44", epstein_exposed: "sha256:3777e392469eb8c7579a533e3fe7a167917275c9cc90d357ba735760ab8d000d"}, key_hash: "sha256:8800dafb8709785e0395e3f1a16ad0076e0db081e768f4f633a2dd6881f0a712", last_seen: "2026-12-09"}

	"sha256:884751d1eb05e826890c8ec337ce6a763f65bfe32a4dfe299eb4ae0a0c239e37": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:19214f7ce3290cdf11e05dd2f2d02595a251e7728e33912e6007d5d61cee9dca", "doc:house_oversight": "sha256:359d228cbf9a2226fe5213750e06061d8bbff43a01a5721841f10f44b6fc8b77", epstein_exposed: "sha256:c17ec2a226d89dbe11498eb43cc3098533efbd2e213d9f942d246584f59d4d57"}, key_hash: "sha256:884751d1eb05e826890c8ec337ce6a763f65bfe32a4dfe299eb4ae0a0c239e37", last_seen: "2026-12-09"}

	"sha256:88490cffad7e58530d3fe51bdb083dbf5ad9c6f7bffa6062f09bd92c666fd676": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2c3fd3a6709b65dbd59fdae85a351e7e3a724303655581bed0a16d0a1bb4bec0"}, key_hash: "sha256:88490cffad7e58530d3fe51bdb083dbf5ad9c6f7bffa6062f09bd92c666fd676", last_seen: "2026-12-09"}

	"sha256:884d638c64efaa4f0ab5188fbc943d8952666a73b2f41f6a0686ef08315d5edf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a4bd420f5d2f74a0296817796c4ad6d663ffd916b36f38d3c881f2864712f9a6", epstein_exposed: "sha256:57acf08294b39dedd26956c7e5d178d497ca2864c929687a560977d18b9763a4"}, key_hash: "sha256:884d638c64efaa4f0ab5188fbc943d8952666a73b2f41f6a0686ef08315d5edf", last_seen: "2026-12-09"}

	"sha256:885a4d16b2933080f4412fdc5bdfcc5ebec94bebdaf6c993fdd6ee03c294f081": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0e1851a15ffb13fa810b7804268460420f77a4a9c1ff3274bf9345deadb27c6d", epstein_exposed: "sha256:cc2bb707110626666936fea2edb286b6330a877c03fc49e9ee458409965e7e42"}, key_hash: "sha256:885a4d16b2933080f4412fdc5bdfcc5ebec94bebdaf6c993fdd6ee03c294f081", last_seen: "2026-12-09"}

	"sha256:88850328d8f81e5dc724658f1ce8b8c40706051b7d74618d94d36208142a3490": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:33bcee4b33eb13da5d63bddbfc4b3df9a1afd7c4d6d580f34036da7baa6dd25b"}, key_hash: "sha256:88850328d8f81e5dc724658f1ce8b8c40706051b7d74618d94d36208142a3490", last_seen: "2026-12-09"}

	"sha256:8894bbe31da163ab95073f5d1f3a658954a4fc1fcc31964e96c3bf8c00c6619c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:30228785343c063781aea414ad6485362af2adc165a04dffbd5720613810fa99", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:cab0a4a333d31540591e348d14e822674439a41b12d30ff7f788927db3d4dbc3"}, key_hash: "sha256:8894bbe31da163ab95073f5d1f3a658954a4fc1fcc31964e96c3bf8c00c6619c", last_seen: "2026-12-09"}

	"sha256:8897fe925692f2f6dcd071b4acbc0eb8a042dec058494dc3d31c0fcd174cc53e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:715a0db74c4b5c2931cd55e75064831761f9020c349328464ab16d2532894a43"}, key_hash: "sha256:8897fe925692f2f6dcd071b4acbc0eb8a042dec058494dc3d31c0fcd174cc53e", last_seen: "2026-12-09"}

	"sha256:88d42b5bb1a001c04b1155d5cba17092c3e922fddc9c11f7807b1d7b71e3a5d6": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:88d42b5bb1a001c04b1155d5cba17092c3e922fddc9c11f7807b1d7b71e3a5d6", last_seen: "2026-12-09"}

	"sha256:88e185f8c2d544b890c7d081ed3f3829dc9813530ade757ae589c21eb758bfb6": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:88e185f8c2d544b890c7d081ed3f3829dc9813530ade757ae589c21eb758bfb6", last_seen: "2026-12-09"}

	"sha256:88f87335942851bb44a9ec46b48e4a79bd8bee445e145976f434fd7112185299": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:86df404138e0f5d0eb6e102b49e832dc0383094b6bfc8fee2cc287077f92d707", epstein_exposed: "sha256:bbe2f1bd06171d1db041b4c18de4d76f2dc2f556d6176d230083bf441d73a296"}, key_hash: "sha256:88f87335942851bb44a9ec46b48e4a79bd8bee445e145976f434fd7112185299", last_seen: "2026-12-09"}

	"sha256:891dda0089a9d2887a6d855d00f922bbe2d2d0b28a076374229521bca0fed5c4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:399289b7d9220f52ceab91dcccaed6583edbd2cd6f5a97f6932ab37fcffe8ca7", epstein_exposed: "sha256:335fb77d50b731970277214879f16ee85e70c09dc13555f3d9a68b12aa1e6e0a"}, key_hash: "sha256:891dda0089a9d2887a6d855d00f922bbe2d2d0b28a076374229521bca0fed5c4", last_seen: "2026-12-09"}

	"sha256:89448b5a22ff03dceb3be74039b6812b4f33d4808850a2a20149d916ea5c7b1e": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:89448b5a22ff03dceb3be74039b6812b4f33d4808850a2a20149d916ea5c7b1e", last_seen: "2026-12-09"}

	"sha256:89c926e890b1d4f8537a64f37065bd458d69d6191048b518c217edc739489181": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8f8bcbe49e8c5e69293800ba02dca45e1438989ba256a4d060410f5c0136c82c", epstein_exposed: "sha256:47721e724eb44a69cf8bcf1f2e8460daa7d3407074fa2daf176167c316a2a4d5"}, key_hash: "sha256:89c926e890b1d4f8537a64f37065bd458d69d6191048b518c217edc739489181", last_seen: "2026-12-09"}

	"sha256:89fe42804f43e4a0f6e00ea9ce7df3270303981ec4402f0aeb2b67a7dfb8f8eb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8745dff20637fefa1f9cedf3fce93dbe0303f2b16a5d016f9f0a7913b6d1690f", epstein_exposed: "sha256:e4aea7f94c9072589b0ef64a8c93083de33277e5453a5d626e1434c5f46db0d9"}, key_hash: "sha256:89fe42804f43e4a0f6e00ea9ce7df3270303981ec4402f0aeb2b67a7dfb8f8eb", last_seen: "2026-12-09"}

	"sha256:8a037cc2669d07e583bbc6ce2327ea22394d7975c21f77691c073bb80dbfa9ee": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:82901f26b883aade9cf52cd880bce8ef79218e94c248f58338617cf2706a9d75"}, key_hash: "sha256:8a037cc2669d07e583bbc6ce2327ea22394d7975c21f77691c073bb80dbfa9ee", last_seen: "2026-12-09"}

	"sha256:8a3c7e23baa06153af856d0b432ada605dd70e4243e1988cc1298deb32aa1b9c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1fe6ed3619c98d484f7498da9951eedf9b14c6f8fbe342c5c882b810ca06062b", epstein_exposed: "sha256:429968e48f87a02f867e7be9f62f9f341564e52833b3a8042af1e948232b353a"}, key_hash: "sha256:8a3c7e23baa06153af856d0b432ada605dd70e4243e1988cc1298deb32aa1b9c", last_seen: "2026-12-09"}

	"sha256:8a4be04ae4440f5b8a1cf32555fb0bc1902ff62aa03777398c8a1a4574f2f71d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:96f6938e8c5692cdf9258052400f80d9c5960de82687c89f95f6b5ce181020a0"}, key_hash: "sha256:8a4be04ae4440f5b8a1cf32555fb0bc1902ff62aa03777398c8a1a4574f2f71d", last_seen: "2026-12-09"}

	"sha256:8a6b1f9d88e2dc1a1627b71c35c04f17a96d182fe7f4caf9189b6f9e716cf255": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09fe1aaf712f3e0a62513b7db745b32f1d353a979f0604165b6f2eb0a718562a", epstein_exposed: "sha256:ce3d352e6dcd38ec83c835ada5d324f20148dc131b464fd6bab03857218cead0"}, key_hash: "sha256:8a6b1f9d88e2dc1a1627b71c35c04f17a96d182fe7f4caf9189b6f9e716cf255", last_seen: "2026-12-09"}

	"sha256:8a86ae43be2957b77fc7a3e9d18dbea194a91c6b36d49f06dcff551be25dc120": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24"}, key_hash: "sha256:8a86ae43be2957b77fc7a3e9d18dbea194a91c6b36d49f06dcff551be25dc120", last_seen: "2026-12-09"}

	"sha256:8aaae1695e270259c515cf40545ab6e91dbcd170c8cf9f89001725464238fba3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0d69c979651151d3fcec7b1877a3806ec6931d7bcbb9f7d64946efb84b33249d", epstein_exposed: "sha256:8c33f166876ec8e7520b17d1fd90deda0ced9b787379c2bd173a96b5613c5866"}, key_hash: "sha256:8aaae1695e270259c515cf40545ab6e91dbcd170c8cf9f89001725464238fba3", last_seen: "2026-12-09"}

	"sha256:8ac362ad2860f17225c310fcf6811f5ff0b244db955fa064b41fcf9e99069428": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:8ac362ad2860f17225c310fcf6811f5ff0b244db955fa064b41fcf9e99069428", last_seen: "2026-12-09"}

	"sha256:8ad6bf84a699baa946f51c0188c1bbcb08ce867d9a7e616767b3d4c10e46c948": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5c0059af85ad781986ec8b7c23a4f65482b6047f740c507bff67a40abbe5e493"}, key_hash: "sha256:8ad6bf84a699baa946f51c0188c1bbcb08ce867d9a7e616767b3d4c10e46c948", last_seen: "2026-12-09"}

	"sha256:8ae1fbead64c3f596225fcd57f48d36a0b18031d6566410253882e6da074551a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3eff8e9e8500b5c3217b2c54caa0ce7748296ce3c2f4ca924c381ba08f0b8b18", epstein_exposed: "sha256:56769d1455d6062423a1ce8e85d589f94ea2a254efe7177cade291d1b6606719"}, key_hash: "sha256:8ae1fbead64c3f596225fcd57f48d36a0b18031d6566410253882e6da074551a", last_seen: "2026-12-09"}

	"sha256:8ae5f2c4fab7c50fce7626b9b245fe4ce32007d7d0f2020c3bd0233debe87758": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:8ae5f2c4fab7c50fce7626b9b245fe4ce32007d7d0f2020c3bd0233debe87758", last_seen: "2026-12-09"}

	"sha256:8b980f22b58263e8c1df3200df1ddfa08cfbfa04fe59ad2b1bbc0b1e990f5562": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4f66aaaa70d2fae33def5c312570868a1ed89b135b926febd3ae55b4196cf537", epstein_exposed: "sha256:55afef2adb6a52b699c6bed1e61bd6ab986f364cf23e625366f95b2b4d6cc6cf"}, key_hash: "sha256:8b980f22b58263e8c1df3200df1ddfa08cfbfa04fe59ad2b1bbc0b1e990f5562", last_seen: "2026-12-09"}

	"sha256:8bbbb653e2458f6818dcf53f7635cde1d16141cb78be9d28642136d4ccf97efc": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:8bbbb653e2458f6818dcf53f7635cde1d16141cb78be9d28642136d4ccf97efc", last_seen: "2026-12-09"}

	"sha256:8c005d7923f4da893e37d685803c427576d3a6283c4bc1dd6042fd329b03be8c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3db88c71d6455781d49c394815b7d7bfb2fb065897ae37e197a3b804de353905", epstein_exposed: "sha256:7b5e5766737b19734fb1121c4938afcf6cbdd569cb45eccb94d975189ade5250"}, key_hash: "sha256:8c005d7923f4da893e37d685803c427576d3a6283c4bc1dd6042fd329b03be8c", last_seen: "2026-12-09"}

	"sha256:8c00b8387d3a759e518ff67c8c6a9e83351f3fc28ef0fc59b9b3075138900838": {status: "rejected", reason: "family link only; no documented connection to Epstein in registered documents (Senate Finance hit was the Foundation name)", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec", "doc:senate_finance": "sha256:01b72014687c71e8ed4391e9c7e2e599a9ce4cda8c40d2e0b4cd72292c8a7d10", epstein_exposed: "sha256:2d456e12bee0a424527e01ff8dd0158d4f3484d639f39f911335a2987fdd0670"}, key_hash: "sha256:8c00b8387d3a759e518ff67c8c6a9e83351f3fc28ef0fc59b9b3075138900838", last_seen: "2026-12-09"}

	"sha256:8c02e323640dba1639c1beb3833fa17a299d33571525ebfcbe02b39d942929cb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:353bd970f5abe0f76000f292ac63b8e1f7d5e6da5de9b16ba9412da836a6136e", epstein_exposed: "sha256:407df232fe6bf7e6a85216bc25c7ef24660b64f3ce07034c283c4ccfa40a020e"}, key_hash: "sha256:8c02e323640dba1639c1beb3833fa17a299d33571525ebfcbe02b39d942929cb", last_seen: "2026-12-09"}

	"sha256:8c383f51d32378aca0f72d96b6ed6f6daa08a1c707d7f6a062493f9f2b9fc4eb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4", epstein_exposed: "sha256:0e0dbf27f7588659c1c5f7867dd0f5153d893e5c5a1c38bd4733dbec2d689108"}, key_hash: "sha256:8c383f51d32378aca0f72d96b6ed6f6daa08a1c707d7f6a062493f9f2b9fc4eb", last_seen: "2026-12-09"}

	"sha256:8c423c26d80ca5141275759ed535783dcc3fe27cff62fe540f4766a23ceddeeb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:785524ec3db4d5c29fc0e8cb6e47d25715f58b771e688e6837bd5f79a6f0c116", epstein_exposed: "sha256:c6bcceaf06d1ad00170a316b3308127e775d23dd41867b3b99a10a0c17aa8541"}, key_hash: "sha256:8c423c26d80ca5141275759ed535783dcc3fe27cff62fe540f4766a23ceddeeb", last_seen: "2026-12-09"}

	"sha256:8c57e614f1e6706a761506a34f6a2a05ee2c6c53776bcc5cf19154595d92a785": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:45b646ad33f039d77e155ded493003ea755f2f2375bf77a588aeee54dc8f28fa"}, key_hash: "sha256:8c57e614f1e6706a761506a34f6a2a05ee2c6c53776bcc5cf19154595d92a785", last_seen: "2026-12-09"}

	"sha256:8c57fb96a5c411ec8a2f8dc426e7a0f08628cbac33ef2f8c6d769f738c027dec": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3d9477c96a79734ab579a9ec2e820e2d1ffccd2ea6c58cd735e890623848b1d7", epstein_exposed: "sha256:3b8ee1883cd599d409cf1cfce375d9d4b12264431dc34905b52f076e6ff9b84d"}, key_hash: "sha256:8c57fb96a5c411ec8a2f8dc426e7a0f08628cbac33ef2f8c6d769f738c027dec", last_seen: "2026-12-09"}

	"sha256:8c7fce255de2d86d7d51b814cdd72c6875fd6af25f561cac5ef827f62e9a97fd": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:8c7fce255de2d86d7d51b814cdd72c6875fd6af25f561cac5ef827f62e9a97fd", last_seen: "2026-12-09"}

	"sha256:8c88e64423de75361671803cebe95c86a1f730979e66603c0c17fb91b844a349": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fcd5e026459339b3940051ffc7574e627f7f987dfdebf84d43192a780dc2e37f", epstein_exposed: "sha256:5f0ec24e6ff335116f716defedf32331cf98e1c45310fa449c1413474f50c510"}, key_hash: "sha256:8c88e64423de75361671803cebe95c86a1f730979e66603c0c17fb91b844a349", last_seen: "2026-12-09"}

	"sha256:8c905a94af91102d77a53a9e60f8fd4ab398a64d3bcf09eb52710f6763a6e722": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f8e28ffd911aba3327c55490c9e1088a73db920b3dce6b0997b83f057f24435c", epstein_exposed: "sha256:8f55ffc07fc1033369bfef88d5792d9c2c99a504c679a25c18f878feaa988023"}, key_hash: "sha256:8c905a94af91102d77a53a9e60f8fd4ab398a64d3bcf09eb52710f6763a6e722", last_seen: "2026-12-09"}

	"sha256:8c97e45e8f125717bff4486e427da39603dccba647fd5adb35dd748af3ab6a2f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c846c731195c9999d6b9a71cd2c6209ba5b79a88eb173d63330d0028b7c71413", epstein_exposed: "sha256:29c05972d44105a84e01aff71e9ae772364ced27938543000a61385f30fc4c21"}, key_hash: "sha256:8c97e45e8f125717bff4486e427da39603dccba647fd5adb35dd748af3ab6a2f", last_seen: "2026-12-09"}

	"sha256:8cb192c377a6c27733f41cf2538a55e854178c00558af70dff7393fa8488bc31": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dd346d4bf52745bf0770a4e4c7fa978cce12d0727b827e39107f8298c8c3bf29", epstein_exposed: "sha256:6611c8b619a6182305d32fb15d89822e5d7276e980d9fb6cbf0dfa903224d6fa"}, key_hash: "sha256:8cb192c377a6c27733f41cf2538a55e854178c00558af70dff7393fa8488bc31", last_seen: "2026-12-09"}

	"sha256:8cb820037bcc99d23f7dbdde12c21602dd21c0a2456ac3fcb8d89f2776c04c12": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:acf0d9a18fa8ec9a9b41c469a66627aca5ba0b35f3589afbd7714acf0810ab50"}, key_hash: "sha256:8cb820037bcc99d23f7dbdde12c21602dd21c0a2456ac3fcb8d89f2776c04c12", last_seen: "2026-12-09"}

	"sha256:8cc3180ea2619da609ab47299c3ecbdc9c5d186b2a941d745addf8b73e89ab2a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:743c85a8216e7b49b608b78ebb23ce986bd0fea4ba1334c53ab3ab9a5a29907e", epstein_exposed: "sha256:e232ba47ef1978c2a2a1dd932f99b2d9c773eaf694ca59f6b4802011e9400e0d"}, key_hash: "sha256:8cc3180ea2619da609ab47299c3ecbdc9c5d186b2a941d745addf8b73e89ab2a", last_seen: "2026-12-09"}

	"sha256:8cc940b84449fc07b80dfc718dd16acdad050daf373b23b10fd6c05d5d10117f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7cfb3889f5011581940c4aad4cee73e2edc74bb973c46f86d7ded98825fe5dcc", epstein_exposed: "sha256:fceb44606d8db7adeb795ca24b97e5d9fd2d1b49f2299575d6ca559f627481bf"}, key_hash: "sha256:8cc940b84449fc07b80dfc718dd16acdad050daf373b23b10fd6c05d5d10117f", last_seen: "2026-12-09"}

	"sha256:8cce7602721c9a69f9e7950e858d288f937c9d1dca9413c990b9269a3195b103": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:63e1dc80304c42777638eac5b4ff6c739fa6532690e371e5c9d7bea0141ee1d2"}, key_hash: "sha256:8cce7602721c9a69f9e7950e858d288f937c9d1dca9413c990b9269a3195b103", last_seen: "2026-12-09"}

	"sha256:8d21c4cf4621e5942abca5146e41c015da2f4aba772f3cca53ea71a36dfa38d3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2fd0ddf42ff473bcdfb4cf71864239d92430fcff0543e1d7e494b7d815017f7c"}, key_hash: "sha256:8d21c4cf4621e5942abca5146e41c015da2f4aba772f3cca53ea71a36dfa38d3", last_seen: "2026-12-09"}

	"sha256:8d5d4e647203a1038843e9f7cd489448c4b89ffcd17d438c4bd7858925f02d08": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:129ed0e5148dea2113a8647c33f2256ca5e1875d61993d0ca557bee57425848f"}, key_hash: "sha256:8d5d4e647203a1038843e9f7cd489448c4b89ffcd17d438c4bd7858925f02d08", last_seen: "2026-12-09"}

	"sha256:8d65cbf9523120c5ff393998c1af9133f7f87400acbd5c5af53ea257511e6de0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e2c53e262d80b33aa654b91ebdb9a95f37676c79ebf36133a2fbba83d319abbe", epstein_exposed: "sha256:92001192a4665d778b824784c0c65885a568a8b391ad1daa3b793628ed6711d2"}, key_hash: "sha256:8d65cbf9523120c5ff393998c1af9133f7f87400acbd5c5af53ea257511e6de0", last_seen: "2026-12-09"}

	"sha256:8d7b5b9e59b69cf3bbf092a65ee9de740fab8e3a762c623c6c42a1a728e92d17": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:63c4062befb26c3a835bafa8eb5034118f08615867ed755d4bc352ef3e3f33da", epstein_exposed: "sha256:0d0226eb282e3ff5426f3db7534dd2094954fa48262982843198b00fd434aae0"}, key_hash: "sha256:8d7b5b9e59b69cf3bbf092a65ee9de740fab8e3a762c623c6c42a1a728e92d17", last_seen: "2026-12-09"}

	"sha256:8d7eb9e8adc51f55034924aec07a33b23ad7fe351e421139a654a1cb586002a2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4024b857b79594ef9225af90d48e6511a46e20d80a3820d730f3e0fba125c15b"}, key_hash: "sha256:8d7eb9e8adc51f55034924aec07a33b23ad7fe351e421139a654a1cb586002a2", last_seen: "2026-12-09"}

	"sha256:8d8041a5302e18a7f10b5e47d18aa1d67222ba9ceef0b19575d974ba81ab54a7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:ed071d7309d3bcd00f4011295a6250be8060decf8cfdbde17cd6f4127296c6f4"}, key_hash: "sha256:8d8041a5302e18a7f10b5e47d18aa1d67222ba9ceef0b19575d974ba81ab54a7", last_seen: "2026-12-09"}

	"sha256:8dcefe65c3d737791b185b40b4423ab6bcacff27c27ca086b0d645c96dde30c3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:632a76bb1d72f76ce96f6103be45fa723c3df17b22a6088f03e78f50695d6e24", epstein_exposed: "sha256:324e6acc396378707feb20857ed577a3af1b080c70836844e4d15f5553bffa6a"}, key_hash: "sha256:8dcefe65c3d737791b185b40b4423ab6bcacff27c27ca086b0d645c96dde30c3", last_seen: "2026-12-09"}

	"sha256:8dd1e2dbacb81ebdfa2cb875f5c89dfbddf3ebdf88c569f3b12f0e0d70e40432": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1e1179b3130fbcf136756cfb6da1d6f9b959d092207f471dcc97c7016214b98", epstein_exposed: "sha256:3cdfa75ace6b464ae1f928a55d47f35f7c1f3bf40db99ffaa8106dccad5a7d07"}, key_hash: "sha256:8dd1e2dbacb81ebdfa2cb875f5c89dfbddf3ebdf88c569f3b12f0e0d70e40432", last_seen: "2026-12-09"}

	"sha256:8def5176a6ab61f5667f4f51099e7bfa3ba636e959b579cf727c43a0130a1863": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:8def5176a6ab61f5667f4f51099e7bfa3ba636e959b579cf727c43a0130a1863", last_seen: "2026-12-10"}

	"sha256:8e35f2ec148ff0119c9a5e5f9efb80fd52ff814cebba8691651e4a84c3301a4b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:47f85823e9224ab05f9c4da4e8294102be0ab58cbffbbfe196214a7317ffbbc2"}, key_hash: "sha256:8e35f2ec148ff0119c9a5e5f9efb80fd52ff814cebba8691651e4a84c3301a4b", last_seen: "2026-12-09"}

	"sha256:8e362789e2d784955697d5c6c776f38cf4f7037ac4285c36c1ab604ce97fb1cc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0440a64e1cd838e8aeeae6c2f7b57779621bd8fae9cc9ba20a09a0f9f572b5d5", epstein_exposed: "sha256:3c0ad768f0a4e44c2b1517d235fad06bf5bfccf023f274f80080af6217047ef4"}, key_hash: "sha256:8e362789e2d784955697d5c6c776f38cf4f7037ac4285c36c1ab604ce97fb1cc", last_seen: "2026-12-09"}

	"sha256:8e554d0aa98e90f47c4ce1c710e5fc6724918d161e35d18f6865648818c202d6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:20d94d79aa4423459ea893cda0ac439d982a9fbfebf0153f6bb2cb9f6892b632", epstein_exposed: "sha256:82acd072ff683109b17b357e60dd85fdae106ffd4008a80dd9600b65881f015a"}, key_hash: "sha256:8e554d0aa98e90f47c4ce1c710e5fc6724918d161e35d18f6865648818c202d6", last_seen: "2026-12-09"}

	"sha256:8e65c62942986d54a0bdb223517742ab486affadce46e12ab33f0bac40045123": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8167677f24a59aad71866694a9bfdb343e5ff073714590e772930d1b6cec4720", epstein_exposed: "sha256:1d3f969ec74b523724f16e24703fb28ac6bd962cea67b7ab6b1a1720a74a648d"}, key_hash: "sha256:8e65c62942986d54a0bdb223517742ab486affadce46e12ab33f0bac40045123", last_seen: "2026-12-09"}

	"sha256:8e76cb34cb4cf3def7966bb2ad2c434fde5f892fb329277d374f42e9900f7c20": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0ed0d5eba69a4ace859caba69f606381efd5084bee2b4669672aa4f371995014", epstein_exposed: "sha256:501e0730406b38847d9b5277e36a10b77dae4ae8f661a114679fcc100745e206"}, key_hash: "sha256:8e76cb34cb4cf3def7966bb2ad2c434fde5f892fb329277d374f42e9900f7c20", last_seen: "2026-12-09"}

	"sha256:8e82180cb2006f80b3655879243c81f79b17035b9c1cd27e88efa3cea248f694": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5694c58987edbce8331b86143a006033cae6957bb3cd182bcdf13a85c2c0b659"}, key_hash: "sha256:8e82180cb2006f80b3655879243c81f79b17035b9c1cd27e88efa3cea248f694", last_seen: "2026-12-09"}

	"sha256:8f2257f2fff5ce8f8a1fe6f4390166773393c6186bc83bf292c0b1362139b7d8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:915e36c98a596c8950743f9690d35e5c32e357d1fd9faf5505c1f88ad9f214e5"}, key_hash: "sha256:8f2257f2fff5ce8f8a1fe6f4390166773393c6186bc83bf292c0b1362139b7d8", last_seen: "2026-12-09"}

	"sha256:8f327e6a8ac0091f5f89329602f1d3bce3a7fd5ad6d33be562ae144ea653c9f0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e9ba93126ca1fa14687fda1412067ad9dac54685360ec8324a31c2a35665c795", epstein_exposed: "sha256:a07c85135741c95851183e354e4dcfd99237dddec8d47d32134d42cd6884e14a"}, key_hash: "sha256:8f327e6a8ac0091f5f89329602f1d3bce3a7fd5ad6d33be562ae144ea653c9f0", last_seen: "2026-12-09"}

	"sha256:8f3e8190590ff38cb316894e4b97075869b6505eb5490baf2c0d06e87b8cf9ea": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:e71833d15f86c66143362a46f24a7bf96a633831c54b5d50b5d3581006e5017a"}, key_hash: "sha256:8f3e8190590ff38cb316894e4b97075869b6505eb5490baf2c0d06e87b8cf9ea", last_seen: "2026-12-09"}

	"sha256:8f3fff8a81ef392dc34d3181310781c19b01c97096f786f55ea957b1a1518f97": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:366fe17279bd68ba63397a616782caff6f40321c8465099fa1eba7841f16a864", epstein_exposed: "sha256:070550120a3ba48f3a6066c5fa9eb14a14a4317094e5d57233d117b30a2f4594"}, key_hash: "sha256:8f3fff8a81ef392dc34d3181310781c19b01c97096f786f55ea957b1a1518f97", last_seen: "2026-12-09"}

	"sha256:8f97e3457da53c1fc79d564a6030b7fbdae5124fcdd9005f538aad09e58c4c08": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:c20f547cda343d1ea37ad011f96ba5217848849547a69f5655d926febaee42cb"}, key_hash: "sha256:8f97e3457da53c1fc79d564a6030b7fbdae5124fcdd9005f538aad09e58c4c08", last_seen: "2026-12-09"}

	"sha256:8fb1dbb347a4dd30027683a72d325196a25ad77e515f148d2ddc7d8ef8676a71": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e262ca9dbef3cdc27c484f9d64b8c8da63e3bbc891306f658cb9c4463a113cee"}, key_hash: "sha256:8fb1dbb347a4dd30027683a72d325196a25ad77e515f148d2ddc7d8ef8676a71", last_seen: "2026-12-09"}

	"sha256:8fc4061952c03672be4d944f3cff7f81491fba8869ee44f9be242bddf136f5d8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e7b158266e1e8d0ddb1af52f8faac4860e60446c9ce19cb030bf89c7be720338", "doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec", epstein_exposed: "sha256:353f2835ec57c539d55e01cd51760053eff3cbe4799e7ddc9591539a7e7de706"}, key_hash: "sha256:8fc4061952c03672be4d944f3cff7f81491fba8869ee44f9be242bddf136f5d8", last_seen: "2026-12-09"}

	"sha256:8fd11769178c94c60454e77003cee9bb459c8fc2391cfc48f2fe991879d097a4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c1829ad2cedbe344eb105191263402942411df75a30d2f935af646f981bca8b4", epstein_exposed: "sha256:b207daeef77c4f4f2cf02ff985929facf672ed7439159df84467c4a0c72fb2a0"}, key_hash: "sha256:8fd11769178c94c60454e77003cee9bb459c8fc2391cfc48f2fe991879d097a4", last_seen: "2026-12-09"}

	"sha256:8ffb7c401265214906cdf37f06e52278c618b20d8b840e8ce3300e3e0cee7b89": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:538cd1813ed25268dde84a75b2d1e8fc3892abc607a68baf64a6c43f6891921e", epstein_exposed: "sha256:d8426fea1a6116116e39a0e95192eb9559053e205afa0b68bcc22b99431441aa"}, key_hash: "sha256:8ffb7c401265214906cdf37f06e52278c618b20d8b840e8ce3300e3e0cee7b89", last_seen: "2026-12-09"}

	"sha256:901b0c612429a3b6a00056b68840ffaa57ad095b3bac2aa72a15e60e7a145cb2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:89fec8202dcf2d4b391e70e5a366021b670cfeb23968317367012a71e68b8804", epstein_exposed: "sha256:5bbaf4d893dc91e548321c076f3500d62e8b9855c7b4517b75eab5c8a17b4c16"}, key_hash: "sha256:901b0c612429a3b6a00056b68840ffaa57ad095b3bac2aa72a15e60e7a145cb2", last_seen: "2026-12-09"}

	"sha256:90363dca68ae295c7cbae0000139e2277b069b68459d6ec00f2637f67776a7c3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:a44cf6f8d732b56524c4c73f6f29cdcaf237ccdb68ebe35a712f73db01e618e8"}, key_hash: "sha256:90363dca68ae295c7cbae0000139e2277b069b68459d6ec00f2637f67776a7c3", last_seen: "2026-12-09"}

	"sha256:906ae0a7b71245dd37aa36bdfc3b6ef7f5c5b6d1ae7809e7e1b75b585cf72f8b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:595ffe836b8df46e1d8d2eec8b9d64d46657e6d756705b54f0f18972638009b2"}, key_hash: "sha256:906ae0a7b71245dd37aa36bdfc3b6ef7f5c5b6d1ae7809e7e1b75b585cf72f8b", last_seen: "2026-12-09"}

	"sha256:906f48595dc5b40e8a4d42ffe46c1faa0f1cea11e9a5b53dea043dc0d2f0e049": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09728fc51b66e94a4fdb705741ddc95cd7e36beefa55fdccb048a8c9d646a82b", epstein_exposed: "sha256:b8dd908c1c69c3b8975f80956ec4332bc39e154e681db3e393cbd3cf4990569c"}, key_hash: "sha256:906f48595dc5b40e8a4d42ffe46c1faa0f1cea11e9a5b53dea043dc0d2f0e049", last_seen: "2026-12-09"}

	"sha256:908c5deb0021bfc95918882f0614da17ed8caa2de3b79f8054797e0c92f463c5": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:908c5deb0021bfc95918882f0614da17ed8caa2de3b79f8054797e0c92f463c5", last_seen: "2026-12-09"}

	"sha256:90ca79bebef36ba4430c2a092fa6bbe33dd71a626dbbe6e805746db6767ef612": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:67640ed87797f033e8fb545490544458f643c02d7e58625b547a7ae01748a78b"}, key_hash: "sha256:90ca79bebef36ba4430c2a092fa6bbe33dd71a626dbbe6e805746db6767ef612", last_seen: "2026-12-09"}

	"sha256:9110e017a9497b21fbd2c82eb8adf5cecbd4d8b36ced1f84a032de6e924673f0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:85301e3b61fe1afa453d8f466d2d49a004ed80f9fd23ac44d4ea5073fc94c6bd", epstein_exposed: "sha256:c6c6b22720433add6dec0d8b96192d18e29b2f65dabd5536176bcdbe0029c72e"}, key_hash: "sha256:9110e017a9497b21fbd2c82eb8adf5cecbd4d8b36ced1f84a032de6e924673f0", last_seen: "2026-12-09"}

	"sha256:913a8ea31d82d9cec79ba1603b6c3051180ac820f010dee355eff7759f0fd27f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:01c0af890ca1ce128311af5d23a6ee6f82f47648d70119fe64eb412fc30b2374"}, key_hash: "sha256:913a8ea31d82d9cec79ba1603b6c3051180ac820f010dee355eff7759f0fd27f", last_seen: "2026-12-09"}

	"sha256:918212fc19025faf04ae43168335f41d43dcbd7273f43912677882815d7b1455": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f985dfd7480073769eb13a34a9b2475f870fd48825953ca3fe39d5c14a46afde", epstein_exposed: "sha256:b02112cf973fb2020bab8147b79e13775e1e4e0ae93a42b4c0fb864c2d2bb517"}, key_hash: "sha256:918212fc19025faf04ae43168335f41d43dcbd7273f43912677882815d7b1455", last_seen: "2026-12-09"}

	"sha256:91b53ae33758fc58083b672d1b4f0d6f0ea5bcc897452176059fc0ef9006e60c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5a36fee8a0b39ad2c1b301c152c4a22de152b1cab6468a12608251e7738597a8", epstein_exposed: "sha256:953babe95624af57873b1d2d8c86c91b442ff7f7817ab99ad39a1c7084a72bd5"}, key_hash: "sha256:91b53ae33758fc58083b672d1b4f0d6f0ea5bcc897452176059fc0ef9006e60c", last_seen: "2026-12-09"}

	"sha256:91fbc8276dba8c38f2ea1294d48b0b932dc2ebd52f6a3916e9fa2f35670ee459": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:91fbc8276dba8c38f2ea1294d48b0b932dc2ebd52f6a3916e9fa2f35670ee459", last_seen: "2026-12-10"}

	"sha256:922432aa2ab60d2e788533ae173898296dcd43b6b16ec77fb51b457e82837bb6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24"}, key_hash: "sha256:922432aa2ab60d2e788533ae173898296dcd43b6b16ec77fb51b457e82837bb6", last_seen: "2026-12-09"}

	"sha256:924d177a86a086cc675a392b2446e575badac7a6756ef3679b98160aaefe9097": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a62a4126100559c611b4164c29c2a635790dc7fb9567340c024127341e3539e7", epstein_exposed: "sha256:467e97e841d4a45cdf378d762cc994223eaad17aa590a9a5a81cf164e6130525"}, key_hash: "sha256:924d177a86a086cc675a392b2446e575badac7a6756ef3679b98160aaefe9097", last_seen: "2026-12-09"}

	"sha256:926053d11d4b964abbfe69e490d201c4fad7d60b7c37a2caf4aecf7c6c763263": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:67d5ad345b5bf6cc71854602f935d3198b366d48739eb6815451035729310335", epstein_exposed: "sha256:ebadb8b8a2e376b0f69072174270c4c80fd8993d26574034b4cb3a91c9948fc2"}, key_hash: "sha256:926053d11d4b964abbfe69e490d201c4fad7d60b7c37a2caf4aecf7c6c763263", last_seen: "2026-12-09"}

	"sha256:92775fd2f2e8088be3a051f52b434c61f95f083d801841ed014b055c945b5ba7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:668b5558b08451ae26422663cfe7554b34955b118c62c8338ecbe898234133f2", epstein_exposed: "sha256:06668fb1257b01c182c07b8674fd6aac7d6083bf16701a8d1236a219e5d2ce2b"}, key_hash: "sha256:92775fd2f2e8088be3a051f52b434c61f95f083d801841ed014b055c945b5ba7", last_seen: "2026-12-09"}

	"sha256:9280947ca88cb35b9443cc6f82a58e5825f7c6118c33c52676e0ea6c226bb3f8": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f6f6fccb346054c2795cfe0a00c1e1b949c15f0ec4422782620578cdaa0a4a89"}, key_hash: "sha256:9280947ca88cb35b9443cc6f82a58e5825f7c6118c33c52676e0ea6c226bb3f8", last_seen: "2026-12-09"}

	"sha256:92a142136b6a4827dce25aea7edc3927b26162d0a2f6d37ae2ae70829e58bea4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4e5672a8bde96cfd0cef454653e7fa8a487d6e1756a3db09a0e626bba843714f", epstein_exposed: "sha256:64485802192275aa824ecc97de0e4fe0005ba1bd89eb9ba81b1f85cc99c05bb6"}, key_hash: "sha256:92a142136b6a4827dce25aea7edc3927b26162d0a2f6d37ae2ae70829e58bea4", last_seen: "2026-12-09"}

	"sha256:92b56d12edbae7643b6c26dc8e1c7acce3fc056e7f6b2e180f4fdc67b0cb9fa5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d4ecc204f4c2ebdac5f8a1941fe7d933dea8a2067ae2b5778bd1b64a2a7153aa", epstein_exposed: "sha256:8a2bd84e4ff5bee24900162c3cdb2c0c26e9163aae11c7ab409aa03b53e6d1ff"}, key_hash: "sha256:92b56d12edbae7643b6c26dc8e1c7acce3fc056e7f6b2e180f4fdc67b0cb9fa5", last_seen: "2026-12-09"}

	"sha256:92f04c16deefc788ca0dfdf9121fd28043f8c2f0b19d310e1a35280ad03ff24e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4e3170d852891750b75b6e5be9427dbdf53b942cab2e104943758a8a390b12dd", epstein_exposed: "sha256:414026e89fae3ae931b18ba1be6f9a5c5dcea595ac53f51f5ef44067a1e9d672"}, key_hash: "sha256:92f04c16deefc788ca0dfdf9121fd28043f8c2f0b19d310e1a35280ad03ff24e", last_seen: "2026-12-09"}

	"sha256:930ce0f426f225744f051f8eba4590ad67b6a5b18a29ef17ca7220e3afe73218": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1c6a1f63353c8cde6d42d2a73d384f7e8880be92c7358f37fc4870f20fc1f07c", epstein_exposed: "sha256:a79be611c479718668c924d58c1d69a249ed488c54479e86f4c7bf2dc8e36f76"}, key_hash: "sha256:930ce0f426f225744f051f8eba4590ad67b6a5b18a29ef17ca7220e3afe73218", last_seen: "2026-12-09"}

	"sha256:932ab613c54db65327511f43702a37d1ee41089758436f971cd38f405b76fa2d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8770e45bfff973dd4075dd1c69eb1bd6a8b98b5162b28d4ef1c42516f9183d74"}, key_hash: "sha256:932ab613c54db65327511f43702a37d1ee41089758436f971cd38f405b76fa2d", last_seen: "2026-12-09"}

	"sha256:9367b97d2f98f12ba8fda6912844bf0b8368b322379a19f3695ea921b4beb0b3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:48cf280a8f16b4182e0cf60cab539b1f32fe948abdfc2fb672cef94d902c6b28", epstein_exposed: "sha256:6f47a810b3738ff8c4668af0e0285ba553aeaa7101bca6b42ec4f91014c09921"}, key_hash: "sha256:9367b97d2f98f12ba8fda6912844bf0b8368b322379a19f3695ea921b4beb0b3", last_seen: "2026-12-09"}

	"sha256:936fa16e5618b8bba4c890d59df060cd16a9014810336586487388e9db77c3f2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:784919e8cc0508e575fbb383e447c184fd613292decced5718ea4430df06e72d", epstein_exposed: "sha256:876a874bb0f78d0780a207790a4bb390d4d3e80e828b91ebac0c4e3564f76ca6"}, key_hash: "sha256:936fa16e5618b8bba4c890d59df060cd16a9014810336586487388e9db77c3f2", last_seen: "2026-12-09"}

	"sha256:939dd6645233db3b4ef1178002c545414e4ca6136b9082c1f6f5cd4fad8f9ec0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a8592c6d9b1e18061e43d6811d672a5ce619f2ba3e08d3e3fb90129653a9d616", epstein_exposed: "sha256:745c7d4847b5518ffd6df6dd73409ae09787a5e93c60947f035c1fe93448729b"}, key_hash: "sha256:939dd6645233db3b4ef1178002c545414e4ca6136b9082c1f6f5cd4fad8f9ec0", last_seen: "2026-12-09"}

	"sha256:939f890a11e8f674563fc4b427082a49aaa70cc5aa1e91bc8d203133b5820ef3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b05394c3caa8172aab71a257682080753a1a20d369c9ceb9948cbedfcbef507a"}, key_hash: "sha256:939f890a11e8f674563fc4b427082a49aaa70cc5aa1e91bc8d203133b5820ef3", last_seen: "2026-12-09"}

	"sha256:93cda26db31946f61ae97bc5902c4e852df4e6203e37af79a7cc5fa3dbb35cb1": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3353858ab11e9354178c307be05bf89b11f37f209e9ee690e665a0b29cb3c598"}, key_hash: "sha256:93cda26db31946f61ae97bc5902c4e852df4e6203e37af79a7cc5fa3dbb35cb1", last_seen: "2026-12-09"}

	"sha256:93cf4eb31b6a2bb544e2418efc1205bb9bdf63cad0bf06b60b3654ead97e9305": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1dc08858fd8b374c0b20b74d69c7772119b4ec9cefd2cd11fba9f9dd9f93b2c", epstein_exposed: "sha256:665f4db81928b9588a8dd84bd7fefd79ff0dc89a9bdf79ed3e4c4b3b6f34bec4"}, key_hash: "sha256:93cf4eb31b6a2bb544e2418efc1205bb9bdf63cad0bf06b60b3654ead97e9305", last_seen: "2026-12-09"}

	"sha256:93e5a832679a8be94a142cdb758c9b9b9a4a613b9dc2ff3a1c9b6f58c376761c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3eb94e26eb8680404f48a1db8c7e28014367079776e732082f58a0f5fa6b0825", epstein_exposed: "sha256:b1b4ec4ffc83f85fe6cf4c141e8da5123701a9c438c8dfe2b629465fd774a00e"}, key_hash: "sha256:93e5a832679a8be94a142cdb758c9b9b9a4a613b9dc2ff3a1c9b6f58c376761c", last_seen: "2026-12-09"}

	"sha256:94341e07189b0c0e1034edcd6bd354ee35b48d01eb22640865ad3f67173c6649": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a5b4d3990db92fa585e185495008c3164cedc276794fc98f0f456ce5ee9ab026", epstein_exposed: "sha256:ea196d0a21b247ce970c8dc00aecaca5d2469f66248de5e279e777266ca46300"}, key_hash: "sha256:94341e07189b0c0e1034edcd6bd354ee35b48d01eb22640865ad3f67173c6649", last_seen: "2026-12-09"}

	"sha256:94558f2aeb644a93078bfd0af4e4fe00d20fca1a9e54b0d975e5e566788e340a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e19455811a549e56ac6c48100bfbb0b8c04667c271a0e9a90854299d26962041", epstein_exposed: "sha256:ef982a6d0b1716dba5418941cb93fcfa31551f70a7b92e88ca14db5f7e9f7735"}, key_hash: "sha256:94558f2aeb644a93078bfd0af4e4fe00d20fca1a9e54b0d975e5e566788e340a", last_seen: "2026-12-09"}

	"sha256:9462d0c517e322bc8a8589428e8a614520bc35e4ea644b6b343e9730ad18ae19": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f5d6a7660eb995dae36ebad7fa667978b85b89ad8ea697319647df866a419d3d", epstein_exposed: "sha256:c99761dae695a96b7ebdd1e081fdd900e69af650a3742c543783a33665795f27"}, key_hash: "sha256:9462d0c517e322bc8a8589428e8a614520bc35e4ea644b6b343e9730ad18ae19", last_seen: "2026-12-09"}

	"sha256:94641146cf612303559c4a8122aa6e3fd36753da411726d22c96646fc0786f74": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:94641146cf612303559c4a8122aa6e3fd36753da411726d22c96646fc0786f74", last_seen: "2026-12-09"}

	"sha256:94c5c2729855098051ee8fde1e66b8748f76d69584894f6ef2c05b41d63172cb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3db88c71d6455781d49c394815b7d7bfb2fb065897ae37e197a3b804de353905", epstein_exposed: "sha256:dfba2d7a8de4cce0739a11f29bfeb8a992d2960d17e4de411b98479c8653f83b"}, key_hash: "sha256:94c5c2729855098051ee8fde1e66b8748f76d69584894f6ef2c05b41d63172cb", last_seen: "2026-12-09"}

	"sha256:950ce43960ed8e6480a2d88ff1a8750ff1211f37034dd57203c3254a1df1afe4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e3533f3a46209c2c20c1b4a522f2db4f9c0330aee5906a44a52b148ded1c1ded", epstein_exposed: "sha256:beea8952795bb69986c0db1b54a8495ff2226a4edacaa98a23965c31485bfee6"}, key_hash: "sha256:950ce43960ed8e6480a2d88ff1a8750ff1211f37034dd57203c3254a1df1afe4", last_seen: "2026-12-09"}

	"sha256:957d7a9a86eb2c8b7e0f553a083117fe8e42b1980291b759caa1e053fe6b085a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:957d7a9a86eb2c8b7e0f553a083117fe8e42b1980291b759caa1e053fe6b085a", last_seen: "2026-12-09"}

	"sha256:9593e65b2fad49a96d88f130ba1879f4d67e9d622af0881e8d9465f8c8c998de": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3810e7a68971d243cf7d0cd2de6c2c660dfc7313a65400c1f5c80e141ea01d42", epstein_exposed: "sha256:119d23c3abf1783b73b340a68d7c442c6558cd73bb795b0130327ed4794117fa"}, key_hash: "sha256:9593e65b2fad49a96d88f130ba1879f4d67e9d622af0881e8d9465f8c8c998de", last_seen: "2026-12-09"}

	"sha256:95b5a3952d5cece8a7fd22d828d239b1fb496e8b1005c919767e040281d05c26": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9156cac853a3b3457051c98264809e9c86249f4ba98fca29e921341dba24afc3", epstein_exposed: "sha256:47bae0973221229b1d4777b9a428477e76bf4a7a0fe1a231c2062edcefe8d432"}, key_hash: "sha256:95b5a3952d5cece8a7fd22d828d239b1fb496e8b1005c919767e040281d05c26", last_seen: "2026-12-09"}

	"sha256:95cf50c1e00df690d00c54b962c09d0823d06f48b7bd0b604249a49206b66796": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:268767e456b2ca593073b3ad735752514afa3be918abb3d1b15330632455d472", epstein_exposed: "sha256:3e6140e3bf8d89b6d0ae0b83b6b1f88ef93339a7e4b7e707549a384b1a1cd277"}, key_hash: "sha256:95cf50c1e00df690d00c54b962c09d0823d06f48b7bd0b604249a49206b66796", last_seen: "2026-12-09"}

	"sha256:960d6882335b3882d6a94024c87125ecefb6c43169345fe44a2b1ac8ecb8db29": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bc2e65164896b372da3b2dc994a2cea0161005d858abd101534c08d41ed632e4", epstein_exposed: "sha256:9af87aa0362d1626eab4e6139cf7f388d48cec748b192bfec2bcf8d199b05657"}, key_hash: "sha256:960d6882335b3882d6a94024c87125ecefb6c43169345fe44a2b1ac8ecb8db29", last_seen: "2026-12-09"}

	"sha256:96202ba4a1b2c5e63aebf01b6c8e2f65046707dcc3b127120bde4c3c10c397f2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8e9288f7f4e10293bfffc96ff96ea6729b6f82755604830bfd3b9a499ea9a26b"}, key_hash: "sha256:96202ba4a1b2c5e63aebf01b6c8e2f65046707dcc3b127120bde4c3c10c397f2", last_seen: "2026-12-09"}

	"sha256:96294ba0d85efe5a9fea28d4f0056478477b46b19826146b6ee5e152d39242a5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a49d2be0c25008213c3330992829cc9e74b6cc83aabc16234ccb3f4f663e9f50", epstein_exposed: "sha256:bb5e8d6d16da1e3a230b8b1ed7247174239049c8429b9539aa0b2b5da62e0b89"}, key_hash: "sha256:96294ba0d85efe5a9fea28d4f0056478477b46b19826146b6ee5e152d39242a5", last_seen: "2026-12-09"}

	"sha256:967e35fdf5109e146b86f3b4954ac72bdab42978130948ded33e03be406a61d8": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:967e35fdf5109e146b86f3b4954ac72bdab42978130948ded33e03be406a61d8", last_seen: "2026-12-09"}

	"sha256:9685d36de25d2ccaef7cd65d7d6d8b678ff421bd27c29982abd3ca612f02f80b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e4208fd50d659625adc02832d5fc8f6d85f7011f003526bf6b185b2073e9d36b"}, key_hash: "sha256:9685d36de25d2ccaef7cd65d7d6d8b678ff421bd27c29982abd3ca612f02f80b", last_seen: "2026-12-09"}

	"sha256:96aec1dcebb9fba41afbb40979c23ad16f841e786594e89727d54e3c1540d007": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:ad3d69ef358c2816ed5ce31c92a257c8c7401d6f0acd41ac2d4ba3406709144d"}, key_hash: "sha256:96aec1dcebb9fba41afbb40979c23ad16f841e786594e89727d54e3c1540d007", last_seen: "2026-12-09"}

	"sha256:96e84c86169624cfbb0a90349cfe897f254ccebc487d3358275d9a2e294b9fa5": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:990c60daf9933bae8f16971ca3da31f6ede5df29a9d1df96c44e57b6bf279e56"}, key_hash: "sha256:96e84c86169624cfbb0a90349cfe897f254ccebc487d3358275d9a2e294b9fa5", last_seen: "2026-12-09"}

	"sha256:97132c3864ec96d15128c8517d6457e6498b87d9563326c1042708149a10b86b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:844884f1153187b273dd96d415f08092bdc879a4abd36aad81d27eb7f3fe8688", epstein_exposed: "sha256:4d6154744809aa511e3dbd5381067d34086e69a98a9b9cdb913dd52baf239323"}, key_hash: "sha256:97132c3864ec96d15128c8517d6457e6498b87d9563326c1042708149a10b86b", last_seen: "2026-12-09"}

	"sha256:971aba5064c39193751a6f7dbd0a642277059744e311adda00b6c56a82088d00": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:70388b6e89df96aeff557b75572cc399cbe618e8447cb48f632c6bf6d0540466", epstein_exposed: "sha256:8cd5f7aa85eab520933adc7907ef2c20b0c9cb4a909bbf3c6b2484a6553aff97"}, key_hash: "sha256:971aba5064c39193751a6f7dbd0a642277059744e311adda00b6c56a82088d00", last_seen: "2026-12-09"}

	"sha256:971e8d45d985d0828ee07d913b42aec5863fce8aed7b59ffa2284a6a69066c7e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ed8ca9fa16c68cf58280ed417f2278dba6ebc6be56cf737655f85d55e8228453", epstein_exposed: "sha256:b10f7d9774a4e5beac4425335f1d7f68edeb896525f5e98e7a758487368b2385"}, key_hash: "sha256:971e8d45d985d0828ee07d913b42aec5863fce8aed7b59ffa2284a6a69066c7e", last_seen: "2026-12-09"}

	"sha256:972679b70d2ecc602f07ecfbf3d8d0823617e02a41b274fa2bc0ee24c1000fa1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:249dd018dbd034bc4e4917751e61399eefdeb19da5f57a2111bad6ce97944bf6"}, key_hash: "sha256:972679b70d2ecc602f07ecfbf3d8d0823617e02a41b274fa2bc0ee24c1000fa1", last_seen: "2026-12-09"}

	"sha256:972bcec83c8f22ac2c7cbd7f4eea5aa89850229957f1d6b65962a07c27662e5d": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:972bcec83c8f22ac2c7cbd7f4eea5aa89850229957f1d6b65962a07c27662e5d", last_seen: "2026-12-09"}

	"sha256:9790672e37c25a7b21ef06f535b7e7f35db30be9d6d9d77b95e6aa610cb43aed": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:9790672e37c25a7b21ef06f535b7e7f35db30be9d6d9d77b95e6aa610cb43aed", last_seen: "2026-12-09"}

	"sha256:97d71ef606a482db01b46ab4d032e483b4309ec0e0b1351443d2267d2ce05f6b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:29438cbad33811cb990a5e69b89068f537717bdbae5935030304d8ee9b5ddb80", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:2a2e3b33dd23a41bc6ef3ae6d219c8b491e47901d3f6813013242d803fe698b2"}, key_hash: "sha256:97d71ef606a482db01b46ab4d032e483b4309ec0e0b1351443d2267d2ce05f6b", last_seen: "2026-12-09"}

	"sha256:9810747adb8ecdf1c1569a2ae7f33e4af64bf8ee4c993d0382eb988ef954781e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:766bd92a3dcefee257261d9923e95799ec82733949ddad0fca2800cffc6244e1"}, key_hash: "sha256:9810747adb8ecdf1c1569a2ae7f33e4af64bf8ee4c993d0382eb988ef954781e", last_seen: "2026-12-09"}

	"sha256:9830621599a65fa0dcf9aa11b90251e6f065c790527b55f415a8cf2db90c68b3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:78ce09e4f1d21172335ec9ec870298b3fe9e1479191b5745cd739f6477034318", epstein_exposed: "sha256:1f30bd4320fc7729394c267309ed1c340c1ee34e2136ec6b546b3842a2ab72cc"}, key_hash: "sha256:9830621599a65fa0dcf9aa11b90251e6f065c790527b55f415a8cf2db90c68b3", last_seen: "2026-12-09"}

	"sha256:9891998518f70e773557ecd5570f74b52d2dee3c2339bff88be51b522d9d895a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d5f39e0d81cf1e023c751f9681e448a9a8ce0c8c6d229ccd86857b0544bc121c", epstein_exposed: "sha256:4798ebccd1ceec771c298dd9183667d10a52f4a4206544102f54f50bd1b10ad9"}, key_hash: "sha256:9891998518f70e773557ecd5570f74b52d2dee3c2339bff88be51b522d9d895a", last_seen: "2026-12-09"}

	"sha256:98aa86ecbcea4a4218d49a1a8475fddd8c71e2bac4291f5150a8d0f8d626169a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c859841cfd3583b3cf21012f5997f49eb4bc0b026c3d542ed1d07cffa4ee319d", epstein_exposed: "sha256:10783de62912d9f7ff09501ee19988bfc67ce71e1f398a11163e4092023f6f1c"}, key_hash: "sha256:98aa86ecbcea4a4218d49a1a8475fddd8c71e2bac4291f5150a8d0f8d626169a", last_seen: "2026-12-09"}

	"sha256:98bd599401204a6461049cc4abf064d00b6be96bfb0dc37d549fe49fc786c64b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:58511a95f320e1a9abbd254605b1c1a0bd35b5b04ddf759904d866f1c9713ceb", epstein_exposed: "sha256:f5a752ae276fd599f4f1cdca2da1d2050484f3d078d8021b028bddd6fdcb6f80"}, key_hash: "sha256:98bd599401204a6461049cc4abf064d00b6be96bfb0dc37d549fe49fc786c64b", last_seen: "2026-12-09"}

	"sha256:98c0525d982e61534a8b20eba23c000140ab366e84b79a8c8ebd778d9f1dba2b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:58511a95f320e1a9abbd254605b1c1a0bd35b5b04ddf759904d866f1c9713ceb", epstein_exposed: "sha256:0c916abc56af458a62ed4af02429ae452a49880b36ac0e0cd134bef0945c4db7"}, key_hash: "sha256:98c0525d982e61534a8b20eba23c000140ab366e84b79a8c8ebd778d9f1dba2b", last_seen: "2026-12-09"}

	"sha256:98ca262a3771841bf12d97684eb914a6e5be4d830aaead81c65cf1aa68f64da1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:71b4b387046dd1916d7165f52c211c9231a8db1c9231abb5d837a1e95f1c4454", epstein_exposed: "sha256:224f8cc524eb705a673361141dbccd21fb5d30ed05f5834a6e3b2be2494e69f8"}, key_hash: "sha256:98ca262a3771841bf12d97684eb914a6e5be4d830aaead81c65cf1aa68f64da1", last_seen: "2026-12-09"}

	"sha256:98fd217d87e8b9d5f32107a204ef90e7a8ebd99014cb5b1c00188f1f48fd9154": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7ae427737da8b608c23806eb400782786a1ca2da81b0ea25d150f57bcca6113a", epstein_exposed: "sha256:8991df9e74a2ea4cd96cd148dd613175ed8adc8475eef859af3d02ea539b9716"}, key_hash: "sha256:98fd217d87e8b9d5f32107a204ef90e7a8ebd99014cb5b1c00188f1f48fd9154", last_seen: "2026-12-09"}

	"sha256:9915b6248f5ca863c7758580ebdd08f84123bec44be842e71171dd6423059f4d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:89f9ae33daff94c965aee3dda22a590abe8c0fdf03cc7fe45c9ef040f3c2f062", epstein_exposed: "sha256:2d22d4cbb803b219ccd629e33c75578ba5941a274aaa063119abde5b33b4c9bf"}, key_hash: "sha256:9915b6248f5ca863c7758580ebdd08f84123bec44be842e71171dd6423059f4d", last_seen: "2026-12-09"}

	"sha256:991cb2de77f979593b19df68adf09c338f34235d3fdc7db0fa71ac24a8532cb3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2144ed7fbdda0fa7fc82219a449788ee1eb22d9d6781e3c7922dc40f507638af"}, key_hash: "sha256:991cb2de77f979593b19df68adf09c338f34235d3fdc7db0fa71ac24a8532cb3", last_seen: "2026-12-09"}

	"sha256:9925112b39d15ab40cb684174faed3f9841fd540c3e1f0796609bda71586bef4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ae19830511037e597b31d7d1c544016f3078d2fad9f246e4df305bd7f37256c5", epstein_exposed: "sha256:23cdd1bbd3785db4e9ae8325a807aae38f5de6c52d4b97e1c4d02e22f3b92d1a"}, key_hash: "sha256:9925112b39d15ab40cb684174faed3f9841fd540c3e1f0796609bda71586bef4", last_seen: "2026-12-09"}

	"sha256:99506b1f84d219eac2a82721aa52a403a9b5619ff76d82a774fcd66ba64eef33": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8dfcae2632522e4d34c96c608eb0412e754569db6e7d6247f7940de3aa3b49d4", epstein_exposed: "sha256:a44ef429db7f06b317945c9c9a780321e2840c1fcafd7da65b3f9e41f41605b4"}, key_hash: "sha256:99506b1f84d219eac2a82721aa52a403a9b5619ff76d82a774fcd66ba64eef33", last_seen: "2026-12-09"}

	"sha256:9957bd406793c18bbe8384cc9f2ab81906475df90bdaba21679182c3e69c7efe": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:24e7c56a881d9472206e22d090b178083dce4ffc7af9740fee75ed868be74a2a"}, key_hash: "sha256:9957bd406793c18bbe8384cc9f2ab81906475df90bdaba21679182c3e69c7efe", last_seen: "2026-12-09"}

	"sha256:995c044922c93ce4825595646a052d53c9d762d3e2cc3d6a3f904cbd99338b60": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:82504dace112be13283a53b2c73a81c02824f6c0f1a3d30dd42e1e8a028f0609", epstein_exposed: "sha256:91bc0ebcc53214c0b5ca14354321f46a927a18a1bf0699ff15bf5462f0ac8381"}, key_hash: "sha256:995c044922c93ce4825595646a052d53c9d762d3e2cc3d6a3f904cbd99338b60", last_seen: "2026-12-09"}

	"sha256:9989e7074ed03188d503914102478366f67d8b261e37ff738ce51f088a37e383": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:f10f409447a7962e6b6fa00df8337dd55c7dec7c4dd4fa5ead3c12d1f33f4790"}, key_hash: "sha256:9989e7074ed03188d503914102478366f67d8b261e37ff738ce51f088a37e383", last_seen: "2026-12-09"}

	"sha256:998c22c44155e1c582d7b8661ab172c142163ac56da3f9c6c6615f89a956b739": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0df5ba33c6a05831ba293952b1b664affa4ac243360392d83ee9ae5148e8c282", epstein_exposed: "sha256:af48ed9f036d08aac15be395b4fd122bdcf194d076714c156a61862a43d0a37c"}, key_hash: "sha256:998c22c44155e1c582d7b8661ab172c142163ac56da3f9c6c6615f89a956b739", last_seen: "2026-12-09"}

	"sha256:99d4fbee8f35bd48b5cce76cf69ec9b9295d34009abf46c2cb325b6af750a5d0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ffc28057b745ccc84f2b4ccee0a2ba3be37a6d0fc2f380a56123825381aa49c2", epstein_exposed: "sha256:24cf0aa658df884f1ca9172ec6fd5b70b21eeb676a4a4a5edb19e163077901a3"}, key_hash: "sha256:99d4fbee8f35bd48b5cce76cf69ec9b9295d34009abf46c2cb325b6af750a5d0", last_seen: "2026-12-09"}

	"sha256:99deb20aeb2ff14029fe02408b447c61792fc79d5ba1e3b8e91e55177db1881c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a59528d5fb962b7f9cc54038a3f9c9f7e3513c4871e019a5427308e821dc9c7", epstein_exposed: "sha256:ac0a532b1219ea43951a159d2a8abd5717758db26b734795a3bff7f87091753b"}, key_hash: "sha256:99deb20aeb2ff14029fe02408b447c61792fc79d5ba1e3b8e91e55177db1881c", last_seen: "2026-12-09"}

	"sha256:99e0073b27c6f079c79f9e407dec0ad73af4be1eb9bb90d5b10219841fa617e7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e75cd9b2c36bf397f0e48133ff5e5d708aff5ec808e293f69940b60a77e101dd", epstein_exposed: "sha256:e255701d56f287ab7bff79cfd7ae819e9458efe3f5fa0ecd543d288d775e0b0b"}, key_hash: "sha256:99e0073b27c6f079c79f9e407dec0ad73af4be1eb9bb90d5b10219841fa617e7", last_seen: "2026-12-09"}

	"sha256:99f5115f729602614f113e171838d5211ac098778ba23417ea47b50c1b10b9fc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4"}, key_hash: "sha256:99f5115f729602614f113e171838d5211ac098778ba23417ea47b50c1b10b9fc", last_seen: "2026-12-09"}

	"sha256:99f987222e9246aa26a4784676ece7c241b0d53de32360a2ffc3acb2d46877a3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7c8e6e7b0f41221275585cd61c9c6650d017696f96bd762403eeedf3df6c229c", epstein_exposed: "sha256:5643e56ecd1c1a4cf5a5e25b2939fc4cb9ae4d3f8fbe23fcd365ce0ca6040c35"}, key_hash: "sha256:99f987222e9246aa26a4784676ece7c241b0d53de32360a2ffc3acb2d46877a3", last_seen: "2026-12-09"}

	"sha256:9a0ee49bf742ca66f33bc03f9bdae1d7b84867c8a0c47819348a5019e744b082": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:3adb362f86bd1facb59df7eb5e40a9333a820f21a077fc85e3839a366920b595"}, key_hash: "sha256:9a0ee49bf742ca66f33bc03f9bdae1d7b84867c8a0c47819348a5019e744b082", last_seen: "2026-12-09"}

	"sha256:9a24831104ca031b9ff37c64ce554057738c772801db4405a94d0cc6f49cda8f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d565877c26870476aef00aa8b9515e10e40f69a818690728f57c5da9d382c727", epstein_exposed: "sha256:0ef840181ca4dce5df44f3d4890e1de33141b3ddb593909ac19ee91ddcccef97"}, key_hash: "sha256:9a24831104ca031b9ff37c64ce554057738c772801db4405a94d0cc6f49cda8f", last_seen: "2026-12-09"}

	"sha256:9a3a50403689c94e8bd81030c60a896613e5d30676f42c8508f216b846b4aa42": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2ebcbe6898ead3f89f21cef72a92c671abed22b2db6751b2b396340f9f06be12", epstein_exposed: "sha256:7c24d36ec8aa7a0d9c54bde679e47884ae330c8ebf31047ce629f84af0afccc9"}, key_hash: "sha256:9a3a50403689c94e8bd81030c60a896613e5d30676f42c8508f216b846b4aa42", last_seen: "2026-12-09"}

	"sha256:9a4e8f7d7655cc9ac2d3fa9a87ce91512b851abae214aa4a6d8944c23ef7702d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9a603197efa466bb9e639f5259e23e25966b9666f209afee0676c3cbdb9b6089"}, key_hash: "sha256:9a4e8f7d7655cc9ac2d3fa9a87ce91512b851abae214aa4a6d8944c23ef7702d", last_seen: "2026-12-09"}

	"sha256:9ab8a7e1efdb2c0dcbc99e420c04882071e179946c1b6deb1797e3d96a3c6199": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:5b0d6e7f4670b007a3c6368b4f7a1e4a21e260a93c220bab4c4c4f4762165133"}, key_hash: "sha256:9ab8a7e1efdb2c0dcbc99e420c04882071e179946c1b6deb1797e3d96a3c6199", last_seen: "2026-12-09"}

	"sha256:9b330b802883013c4bd9956be1d43e238aff4188e4b31fb368c46bdb019e3815": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e75cd9b2c36bf397f0e48133ff5e5d708aff5ec808e293f69940b60a77e101dd", epstein_exposed: "sha256:2a41f326f94d598400c3cd1865618caee70d340fa3f3db9a1d82db8d8cfc90a0"}, key_hash: "sha256:9b330b802883013c4bd9956be1d43e238aff4188e4b31fb368c46bdb019e3815", last_seen: "2026-12-09"}

	"sha256:9bc175154a928e87a959c385d723ad941544a24140baca798b1ee78130cb3ded": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8e967e3100277f821a6bc80b79e9936c9f6493b5ab1d8c044234355a59f07951", epstein_exposed: "sha256:3c41689eb362c1ef7b13df9d4dff44cf1e6829b8eb6fc42311363d56c6cc1335"}, key_hash: "sha256:9bc175154a928e87a959c385d723ad941544a24140baca798b1ee78130cb3ded", last_seen: "2026-12-09"}

	"sha256:9bc9ebe6d60413186385e40d9299f49fe8568665ce204cb0b000a8c25015b729": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:76eae18960b13e98c84c4ccaf122869537aa43caa09b9b7a725280ac8bcad972", epstein_exposed: "sha256:aa2dc03545ccb1b7e2e1af3fd7dbf0d82ef90da329f0b1fd7c1bb5c8d454980e"}, key_hash: "sha256:9bc9ebe6d60413186385e40d9299f49fe8568665ce204cb0b000a8c25015b729", last_seen: "2026-12-09"}

	"sha256:9bd8197be00411e51e21bbdf2b74e55568b471e1759ec97b06cc18cfe1d3bdfa": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:541968fb08e2bbdbc5f58cb55192e4abd0a28cdf4214810bf3103190ddd3c6ad", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:b077f136a011cdfcdf825545b50b6c64add8b5d71de196514d23dda5974f1e9c"}, key_hash: "sha256:9bd8197be00411e51e21bbdf2b74e55568b471e1759ec97b06cc18cfe1d3bdfa", last_seen: "2026-12-09"}

	"sha256:9c06e3de4be2c0a2372ab8aaee0f5e3e8421aceb3d95e67d77e16a0a9fdf6d01": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1c865c691378e299d53a5fcf0d3941b6371ecfb9ae4eb6195917939b500f3e07"}, key_hash: "sha256:9c06e3de4be2c0a2372ab8aaee0f5e3e8421aceb3d95e67d77e16a0a9fdf6d01", last_seen: "2026-12-09"}

	"sha256:9c6a1f65dae75335c4cbf49b16dffbef5990a731d17f9a7a9b163c06e8355907": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9544291f4fcff1c5843900352ecbd2e51df4b41d41dbb6683b92714b25057e0b", epstein_exposed: "sha256:83e97365e46e13e09b3e7ced46e5a7bb5fc16186b9fb9e807420974ef81dba8c"}, key_hash: "sha256:9c6a1f65dae75335c4cbf49b16dffbef5990a731d17f9a7a9b163c06e8355907", last_seen: "2026-12-09"}

	"sha256:9cb2cf86ba1d4ce14386f62614456342369f9546f4734c16508b71f67964c58a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e82e171064ad25185438d4f09301a7a691ee76382eafe43fdacd11170a48364f"}, key_hash: "sha256:9cb2cf86ba1d4ce14386f62614456342369f9546f4734c16508b71f67964c58a", last_seen: "2026-12-09"}

	"sha256:9cc0428491d1daa77ee1821aad62ce87ed8ecb04f68d7ef41b11ccc28799d6f7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d87bd5afd762eab9c8e5ec1066aa409ee8b0bcc467071e4ae9f19d9bcb9fb70c", epstein_exposed: "sha256:f1b697818b4532b011b83112c2e7e1968f9cd155940e3e6f79c7776607cdd7e3"}, key_hash: "sha256:9cc0428491d1daa77ee1821aad62ce87ed8ecb04f68d7ef41b11ccc28799d6f7", last_seen: "2026-12-09"}

	"sha256:9cc8a4bf1a0fce7e8ff3a972eb724ceacfabf029345c0b165144809f65b8d4a0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:89f9ae33daff94c965aee3dda22a590abe8c0fdf03cc7fe45c9ef040f3c2f062", "doc:house_oversight": "sha256:73d748da8a0ae3079acd337d65877c765d8f953a40344f1dbae763248bb86641", epstein_exposed: "sha256:15148f000dbf98b82c305328d80d5148076305455cd8caac62913bde43aab51a"}, key_hash: "sha256:9cc8a4bf1a0fce7e8ff3a972eb724ceacfabf029345c0b165144809f65b8d4a0", last_seen: "2026-12-09"}

	"sha256:9cd3f44d4dfa33b960503734a96ecf813cde1ab57873a075d0ac41de750a5c12": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:12cff8de643b2dafdf63292c560ec8f728ee0835682f20b96ad619fa12fe5265"}, key_hash: "sha256:9cd3f44d4dfa33b960503734a96ecf813cde1ab57873a075d0ac41de750a5c12", last_seen: "2026-12-09"}

	"sha256:9cd582927032d808777f93a7c0d7c9e4f048a85c7f85d5ac8558b8ddac9bfaf2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:19d098bda934761a5cd8f3c629f7c93de57706f88028b0ec1d6cd9f866a2d29c"}, key_hash: "sha256:9cd582927032d808777f93a7c0d7c9e4f048a85c7f85d5ac8558b8ddac9bfaf2", last_seen: "2026-12-09"}

	"sha256:9cdf9f064cab8211407f10c8d68ebc305badde2b024f768e982a04d850e1de1d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:027769d36ba4675ed1db63a5d798b521f2f6be4d7fbd463a84130f84f77cddbc", "doc:house_oversight": "sha256:a0d1ab345049dadd166e6756890cfeb0b7bff47bc38d88e30abd2cd94cecba31", epstein_exposed: "sha256:b53ed1cdd47df607383659805a8f1e0cd7cd243914f9f2cd15c6148e1ba5f957"}, key_hash: "sha256:9cdf9f064cab8211407f10c8d68ebc305badde2b024f768e982a04d850e1de1d", last_seen: "2026-12-09"}

	"sha256:9d0f625090c6e2312e442cd79a9c608f6696a064fc52545a39e9e9ad72997c0e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ecc4b5bbcab28cfa652e27474fdab0a1ebc38ec2f269f64cd869b2252301b343", epstein_exposed: "sha256:dc59010b7be5e0b6c5b3143967be78ec35c25c537d8e1a2998fb88f7cbb77717"}, key_hash: "sha256:9d0f625090c6e2312e442cd79a9c608f6696a064fc52545a39e9e9ad72997c0e", last_seen: "2026-12-09"}

	"sha256:9d1c14b5b39e8efb383915c46281d683a188e855dec7a8fdd95e3adea043414d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a59528d5fb962b7f9cc54038a3f9c9f7e3513c4871e019a5427308e821dc9c7", epstein_exposed: "sha256:3e7a79ce55ab6761c8937d38208653243ea38ae33e54baa8812a0165f776395b"}, key_hash: "sha256:9d1c14b5b39e8efb383915c46281d683a188e855dec7a8fdd95e3adea043414d", last_seen: "2026-12-09"}

	"sha256:9d2b63554ea7e769ba7a2e5e109ed9ad07c3c05a0f4fdaa3f3cd40b5944f3563": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:fa99b9249899c0139955b8d6248a94698bd891b400bb48697882b379260c59d0"}, key_hash: "sha256:9d2b63554ea7e769ba7a2e5e109ed9ad07c3c05a0f4fdaa3f3cd40b5944f3563", last_seen: "2026-12-09"}

	"sha256:9d4cf23be69f9286647d9bb7273f2e08bbe3652671d40c5e36af15cb375edee3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7a1d367bf0183925e415a9b8c03a532de21e9f3e51aac57f8fce590e2ba8b824", epstein_exposed: "sha256:6a1fe43ee2436029a0b726a82682f6dc22464f5e1780495c40c2e7ec4dbf52ee"}, key_hash: "sha256:9d4cf23be69f9286647d9bb7273f2e08bbe3652671d40c5e36af15cb375edee3", last_seen: "2026-12-09"}

	"sha256:9d597523721b06a91399d036677d1c75eee68b9a0d3565186bbfd8d1e91ae1eb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f9f08a97f35f9f4b2ef92d7a7bf237a3ab752a69a978cfec53bbe34330a87784", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:4934f56692f28297545d699cb0cdc63f42c7d688fafb2f1d567976e0440a4102"}, key_hash: "sha256:9d597523721b06a91399d036677d1c75eee68b9a0d3565186bbfd8d1e91ae1eb", last_seen: "2026-12-09"}

	"sha256:9d6371bebc0e267fe305512f1d98be95d7692695cce1866bd8e90ca858efb15b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5ce9bae2f29f49da1bcf13215cc427f5ee1022cb3b2b347f0854a3c8367fbce6", epstein_exposed: "sha256:889e9c725460dd29ae6a5facb6b48b61811a3776fa486fb05722ff9789945096"}, key_hash: "sha256:9d6371bebc0e267fe305512f1d98be95d7692695cce1866bd8e90ca858efb15b", last_seen: "2026-12-09"}

	"sha256:9d868fa61eb7c74d4e7d5230b44ccb2be7b8c8cec5cc39c7fae36e0385153f53": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:37f4184e7d5a9ac0742927bf36852eebf21ebfb11feec5bfe30be4a41c4742d0", epstein_exposed: "sha256:4aa9f358b1b66a3ccba304725844051a6485f2a9f7f83ff70d8ec77430086716"}, key_hash: "sha256:9d868fa61eb7c74d4e7d5230b44ccb2be7b8c8cec5cc39c7fae36e0385153f53", last_seen: "2026-12-09"}

	"sha256:9dadc1bcda385b095c0736002112aafb68ef7c1bf61aa27a902ede3c37e62b30": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0a6449640f8f419ef5f4f2372e38a85a8ee2733a883f444c4398a05f120ebc03", epstein_exposed: "sha256:0b286f6569ccdca6841257eaaae5ef2b497889b2a43fa14b10f0e191fec9fdba"}, key_hash: "sha256:9dadc1bcda385b095c0736002112aafb68ef7c1bf61aa27a902ede3c37e62b30", last_seen: "2026-12-09"}

	"sha256:9dc8578e865aff14550569419c6a79bae185a000ca6c407cfd1b032d99a9410e": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:9dc8578e865aff14550569419c6a79bae185a000ca6c407cfd1b032d99a9410e", last_seen: "2026-12-09"}

	"sha256:9dee36b4942352cb4c25807db6bdf94eae446d8b29d567abab86b04eeb500407": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3a542ae12453f250ec18b81bbafd26231b6c1570c37d15974f577497b59684d8"}, key_hash: "sha256:9dee36b4942352cb4c25807db6bdf94eae446d8b29d567abab86b04eeb500407", last_seen: "2026-12-09"}

	"sha256:9e05339cd3939fbe45ca9cb60c4e9024adc98f04dcb8966f846fab26a789e867": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3a4fb909eead106cf0a13326e9eba0dff36a816c7f6eafd84ffc5f10149ce65d", epstein_exposed: "sha256:ef06a02e1701f470afc0c0bce9cc1eac1ecd1e96feafe67162a601e3a7c8e25a"}, key_hash: "sha256:9e05339cd3939fbe45ca9cb60c4e9024adc98f04dcb8966f846fab26a789e867", last_seen: "2026-12-09"}

	"sha256:9e37b721157445b99880fa210627220690b75762f8e26c80f9016e402af46fe5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4e5672a8bde96cfd0cef454653e7fa8a487d6e1756a3db09a0e626bba843714f", epstein_exposed: "sha256:fae40bf92156f806e039ea1d4a531179b364d7e1e5e82be060536fb31bbd9f18"}, key_hash: "sha256:9e37b721157445b99880fa210627220690b75762f8e26c80f9016e402af46fe5", last_seen: "2026-12-09"}

	"sha256:9e43334f99bf5e7cad944d85c823e1d656a70ccd3c5e74c044059eb2cde1690a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:30416a61fd1436a10505da0ec55713ea1e5656e233afb2e05e17d02849cbcbe3"}, key_hash: "sha256:9e43334f99bf5e7cad944d85c823e1d656a70ccd3c5e74c044059eb2cde1690a", last_seen: "2026-12-09"}

	"sha256:9e4f476f5feb704647a2f5f2182b11d24b98aea52fe512518be3afaf39959ac3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34ec1686234df600fa1d4af687307f7b8ea1a590a7d1b0356c2a7fc8c7f6b3fe", epstein_exposed: "sha256:aecb996cdf54c98c36bb30c7a3dbd68001c36966988845cfd145aa26a294f891"}, key_hash: "sha256:9e4f476f5feb704647a2f5f2182b11d24b98aea52fe512518be3afaf39959ac3", last_seen: "2026-12-09"}

	"sha256:9ea21c877e74b9764c1a0644fc84b6e94c4fa150abd9579e9c194cda534e91cb": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c8199632bca1e6be11b223c3e14ba2b63b8b491e42346feb0fb90d3c08d066f5"}, key_hash: "sha256:9ea21c877e74b9764c1a0644fc84b6e94c4fa150abd9579e9c194cda534e91cb", last_seen: "2026-12-09"}

	"sha256:9eea3f529b2aeac1207ea91d67f8a4f8741e96142188836bae8257ed895efb75": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3c23eecb71f17a82bb8a567c901a1a26fa66986e88a4acbf29a90a2ffab469b0", epstein_exposed: "sha256:2005c07c1004ee8e0ceb21ab30259a8d4cfec0a1db0c45c7a5c907dac5779106"}, key_hash: "sha256:9eea3f529b2aeac1207ea91d67f8a4f8741e96142188836bae8257ed895efb75", last_seen: "2026-12-09"}

	"sha256:9f21650392ecf08cc95304aad59399c915aece8bf597c9602e2c06a6e3dab3c0": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:bbadf52d611788515b2aa1ee18bac5fb1166532792097336125411543afd314b"}, key_hash: "sha256:9f21650392ecf08cc95304aad59399c915aece8bf597c9602e2c06a6e3dab3c0", last_seen: "2026-12-09"}

	"sha256:9f394be2df28ad91c1316721f3b20e65578d33ae67c114630e06b392d7db8448": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8be9591bedd004a353f42c1c8e1e7b0f118a3e78a4b0a7eaf2d0a4fc7e824b61", epstein_exposed: "sha256:04d093e0a11725e57dcc931657a5aabbdc7a3162958e36c0b50c173f21bf0e8b"}, key_hash: "sha256:9f394be2df28ad91c1316721f3b20e65578d33ae67c114630e06b392d7db8448", last_seen: "2026-12-09"}

	"sha256:9f43bbe8b48c4af1d010e3ea31cb655ba0eeb2fda0f2aae330300bf0b9876331": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b174b934209cea6d8cc354fdcee0ee951f4a5c2cd2f5747d617e3946b3ac3c3a", epstein_exposed: "sha256:5b8f6301c9345ae63850cfcd4a6646fa3f9578aad19602d65d42c89a47ef3c32"}, key_hash: "sha256:9f43bbe8b48c4af1d010e3ea31cb655ba0eeb2fda0f2aae330300bf0b9876331", last_seen: "2026-12-09"}

	"sha256:9f5ca59add36b0c422c7977d337971e9a43d37c157a967c254ba6c63be4d0510": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5fe8c310a7daa60a2c67e670864fcf7569ac65dd490e4b346ee16817de3a886b"}, key_hash: "sha256:9f5ca59add36b0c422c7977d337971e9a43d37c157a967c254ba6c63be4d0510", last_seen: "2026-12-09"}

	"sha256:9f79e3a7c716bc8bf66574b54cd44bb82304ca5388eaec24f56225a56be59e84": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9c9bd5ffb9a3dee1ae8a258c8c57505d8e9fddffbf23c1544a2e1d013cb50ba1", epstein_exposed: "sha256:ad4f219e154aa93e87d6637258f12da540464dfc1a92ebfa19271bb04efcadc0"}, key_hash: "sha256:9f79e3a7c716bc8bf66574b54cd44bb82304ca5388eaec24f56225a56be59e84", last_seen: "2026-12-09"}

	"sha256:9fa2ae5b7ea8c34040ca27a5b90d7e7b0091c632db3b9aa96d143f89bf888750": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:04f546c07fff03c72aa6e3236e01da085b317e99ec174a3b66d52676412956b6", epstein_exposed: "sha256:616f13562c087e1d74718e423c8ce6e39f36cb80cff55f7bc3ae9578416d9733"}, key_hash: "sha256:9fa2ae5b7ea8c34040ca27a5b90d7e7b0091c632db3b9aa96d143f89bf888750", last_seen: "2026-12-09"}

	"sha256:9fbaa8bd5cbdfa3e821cfd503fe56733e5c850ab61a284199f5a9f95a0af25cc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1ae4bf07609202449a4c21ca5148b6dc1921d0bdaf1d19a01aa83e10214a3a6e", epstein_exposed: "sha256:8eb7b5fa4479ca81f696ddabefa5c36d3ce35441c2a4eb8a2a5e8dc74155ebe0"}, key_hash: "sha256:9fbaa8bd5cbdfa3e821cfd503fe56733e5c850ab61a284199f5a9f95a0af25cc", last_seen: "2026-12-09"}

	"sha256:9ff0f0a3287e4b6d7fdeab03f7e2dae2e9dcce997f4b6cf5a9834d7bc6f1a129": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:db7853ed148fdc93a5abb625a9dbb5016e3c25fc189bcb4cb41243d183b931a1", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:19f730a7c78600fe3caff8cbdb8eda87069a249c9edacbf69dbcf26dbfe65019"}, key_hash: "sha256:9ff0f0a3287e4b6d7fdeab03f7e2dae2e9dcce997f4b6cf5a9834d7bc6f1a129", last_seen: "2026-12-09"}

	"sha256:9ffbfd6b1a5c3a218c37650bb33a07363fa1ec6af123417acbf6b8bd8de4d2d9": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:761e8f7dad3132334fa785fc80d6e0324dae2900cf1204baabf970d0cc322497"}, key_hash: "sha256:9ffbfd6b1a5c3a218c37650bb33a07363fa1ec6af123417acbf6b8bd8de4d2d9", last_seen: "2026-12-09"}

	"sha256:a01d233120bf39834c9cec8dc4ab3ca19bc4283ed00555698f9bda66e956d243": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:daf67aaad4d791fbc40040ab98a5c66984b38cfb06f38ec65519a9db8db2c3b6", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:1cbcf1b09206795e3d67d2544fb26767b551105b9c90dd5d3311874636d4626a"}, key_hash: "sha256:a01d233120bf39834c9cec8dc4ab3ca19bc4283ed00555698f9bda66e956d243", last_seen: "2026-12-09"}

	"sha256:a037713db24cea40366e6282f869aeb2fd49d97d9ab8781c75109db87dad156b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6bf51a0c98bda5bf6fdc2327fb28d27a22a04ac5607c1f1a88c68593fee372b5", epstein_exposed: "sha256:fad20ccea6a364f76624f5ddb792891157719d48f3dd34223f0fc7d9929456e3"}, key_hash: "sha256:a037713db24cea40366e6282f869aeb2fd49d97d9ab8781c75109db87dad156b", last_seen: "2026-12-09"}

	"sha256:a0610b62231cc602c38a085604f4c7fd57c0e2c697a1f1fb19b8951da1429418": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:71526bd1200fd22ea480f8f47768ff4badcb348bb85e27aa6974fd6c28f5c556"}, key_hash: "sha256:a0610b62231cc602c38a085604f4c7fd57c0e2c697a1f1fb19b8951da1429418", last_seen: "2026-12-10"}

	"sha256:a09d08409255db00e4f30144fe080005d49f97f832cbf3ae76fa74ac21c92486": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:eb1079444aed4c4fc8d7460f44a1a5d3e51b0855e4213ebfe26f47d430f5f8f4"}, key_hash: "sha256:a09d08409255db00e4f30144fe080005d49f97f832cbf3ae76fa74ac21c92486", last_seen: "2026-12-09"}

	"sha256:a09ec9f1bdf9ab7e63fb794809467d437aa6f9baa93340b18fb5dd5bd938948c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:92e3a379ca6c81ee292e3511678a057d598145190a0bf50c4c8b5098269a994f", epstein_exposed: "sha256:a2b457bef8f163070711efb160e7cd0c70c37d093dff806ff8b7e8d77e6e8dcd"}, key_hash: "sha256:a09ec9f1bdf9ab7e63fb794809467d437aa6f9baa93340b18fb5dd5bd938948c", last_seen: "2026-12-09"}

	"sha256:a0b9c6810b2829ffefd5c7d10684a41f5ffedf5837a4b932439dfed179294454": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:05928f010d6f98a18ffa9a745da94f477afc90d0f0ae5f2c513466c99df7eebb"}, key_hash: "sha256:a0b9c6810b2829ffefd5c7d10684a41f5ffedf5837a4b932439dfed179294454", last_seen: "2026-12-09"}

	"sha256:a0dd4acb87b56a341d543ddbc3c7abe0c4b644de503bb0ac5b218796b7b99e2a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e58a8d2c684fc37f5680fd5c33d76fe87b35de9a5dee0e5a155419babe10b33a"}, key_hash: "sha256:a0dd4acb87b56a341d543ddbc3c7abe0c4b644de503bb0ac5b218796b7b99e2a", last_seen: "2026-12-09"}

	"sha256:a10d8aa9cbff0b65822e5b08755301eccade23303acd3c1e3fcca022729de6a2": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:a10d8aa9cbff0b65822e5b08755301eccade23303acd3c1e3fcca022729de6a2", last_seen: "2026-12-09"}

	"sha256:a153e1f55e25cac471249578d7201baee02b486906279a8e79a9951fcd66a5fb": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:48d5fbe1fe9babfd218d4eb655fc14799088ff1d08da41cfe0854cff27a620a7"}, key_hash: "sha256:a153e1f55e25cac471249578d7201baee02b486906279a8e79a9951fcd66a5fb", last_seen: "2026-12-09"}

	"sha256:a16e0e9f34bc85bed6e09074c33e413f1d3d3192c22848925265d6acfc6bca19": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:019c0ba0d230f99a9253c763890bfd052e5bb34b995bfacd8da5a1ec2e89939e", epstein_exposed: "sha256:63df7f87fce767498992bd8ebbce070c5ea34725f4aa3f0dbeee0a704f4637b8"}, key_hash: "sha256:a16e0e9f34bc85bed6e09074c33e413f1d3d3192c22848925265d6acfc6bca19", last_seen: "2026-12-09"}

	"sha256:a18ec2e026fa59675c3d8f037a689164c502f5b1aff8be369d36854a1f2eddbd": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7f5ce1b35f5b1040c345e8a106c7193ed53671636e99f3c1157bbe5a27115125"}, key_hash: "sha256:a18ec2e026fa59675c3d8f037a689164c502f5b1aff8be369d36854a1f2eddbd", last_seen: "2026-12-09"}

	"sha256:a1951ba1bb7236e98339f79d35b5b3983b77db59df5240b35febff1761401d64": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59f801f669c371eff0298e79e1735af4323dc369c9f4a643e7e4852ba8d139c5", epstein_exposed: "sha256:ba364495e17c912770ec566c79458cf3f432539d7dad240c511d528256c51122"}, key_hash: "sha256:a1951ba1bb7236e98339f79d35b5b3983b77db59df5240b35febff1761401d64", last_seen: "2026-12-09"}

	"sha256:a19b7485d97a0cba3ffa6f8f3bf8bba8f36c780a14dc5ef999855f8717bfd4fe": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f4ed50b0042f252f9858200fa7600f7192325eb4d96f3c5a92ab088c8434a7f2", epstein_exposed: "sha256:fcd15cf619dfcd7ef94716df57fe0e0c1d29149964286436f38b13a64d942e06"}, key_hash: "sha256:a19b7485d97a0cba3ffa6f8f3bf8bba8f36c780a14dc5ef999855f8717bfd4fe", last_seen: "2026-12-09"}

	"sha256:a1b8fef39deda12f6b0a416bbdc892b707b1e29f17124a16ba1c0471a575b562": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:6a1d6f6015d2d4cabca523309051c44a04b7c66c9f83196c6defead3791a51a6"}, key_hash: "sha256:a1b8fef39deda12f6b0a416bbdc892b707b1e29f17124a16ba1c0471a575b562", last_seen: "2026-12-09"}

	"sha256:a1c7e4a260b7e40c1172ee129c18aee36e86378396a70f3547cdcfcb485fb35d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:46afe0a1633919ff2294e880a29103dcbd08f8823d7d5db4725a0125950cbab7"}, key_hash: "sha256:a1c7e4a260b7e40c1172ee129c18aee36e86378396a70f3547cdcfcb485fb35d", last_seen: "2026-12-09"}

	"sha256:a20dadc954d7e51ab68c2d7a46453277a9228b430a85695eae04a9c7e68b9a07": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6d31fc1c55825a895a30f0d759cf8d0f4087203e87dab6e7933cefd7dea264ab", epstein_exposed: "sha256:6c7600752a534b426e6c2e7447ceccf01e22d1f5cf340e3d78e531968b33bf75"}, key_hash: "sha256:a20dadc954d7e51ab68c2d7a46453277a9228b430a85695eae04a9c7e68b9a07", last_seen: "2026-12-09"}

	"sha256:a20df7862c9781e9f97dbbb0d95d071f74ccc3d8e4e29fa13934b15df77ca813": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f39a7dd786a812c9fb45653512abf8814fdc8179eb59858908a271bc11370ab4", epstein_exposed: "sha256:a535cba71a44c4debed01d9cdf57e073c44c7dad4854705fcdf265a3eee0612a"}, key_hash: "sha256:a20df7862c9781e9f97dbbb0d95d071f74ccc3d8e4e29fa13934b15df77ca813", last_seen: "2026-12-09"}

	"sha256:a260774c641eeb94ab6676646aa705849c596e004a0838592e2cc3db7d3d9a7d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:373de57564f6d06f5733d9d2b72fd7c4a694a4e03eabd9d24f111a2c3c39acb2", epstein_exposed: "sha256:e52804c880f3767b78d54591fc7f04871ffe333a57d996222c82a80540faabda"}, key_hash: "sha256:a260774c641eeb94ab6676646aa705849c596e004a0838592e2cc3db7d3d9a7d", last_seen: "2026-12-09"}

	"sha256:a2b75a536c92f5262efc457deaa12c9e4b6c91a769890315b8d9d62c1a975be7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:55227c3e425f6f32cce4947ff68274bedb6aec9de90d7601ee60a8f92722f49c"}, key_hash: "sha256:a2b75a536c92f5262efc457deaa12c9e4b6c91a769890315b8d9d62c1a975be7", last_seen: "2026-12-09"}

	"sha256:a2b86bd8f20e9e420e5c9642ec6c3297e80e0fdbf82a5e0325d54ec72ec8a172": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:785524ec3db4d5c29fc0e8cb6e47d25715f58b771e688e6837bd5f79a6f0c116", epstein_exposed: "sha256:83206da589001a522e7d59df6f5f4363e62d4924b31ead712bc709e738e4f66e"}, key_hash: "sha256:a2b86bd8f20e9e420e5c9642ec6c3297e80e0fdbf82a5e0325d54ec72ec8a172", last_seen: "2026-12-09"}

	"sha256:a2cb33bcbc60bbbb078c8f36d7afeb9d17e98667bb240eff442c5267f3bd7849": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fd03bda4b46633beab1ce8a5bf9d1884e10af2603b2a48729e396a7e13b202f9", epstein_exposed: "sha256:9ccb66336dd1b3fe6205ba5c7c4ecbd534c18da071ad4907a80753d91ab61a44"}, key_hash: "sha256:a2cb33bcbc60bbbb078c8f36d7afeb9d17e98667bb240eff442c5267f3bd7849", last_seen: "2026-12-09"}

	"sha256:a30ea2a27a7710acb11fd0b5b6acf98ab1000ca76b19388b7e49e59d183a68e8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:327378fa2107f5f71081f42635bb20fb62cd1e9a8da87d8b61ef332a60b80029", epstein_exposed: "sha256:2f4daf335669476f986c41cd4f01cb44ccf3bbdc3194267eeb28033f2f39cdf0"}, key_hash: "sha256:a30ea2a27a7710acb11fd0b5b6acf98ab1000ca76b19388b7e49e59d183a68e8", last_seen: "2026-12-09"}

	"sha256:a32df71f806144700bd1cc68e833184385c02b3d0925c3efcace09bbb489c44e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:669bef9577bae35c73b52f66be14bdb0faa2a31caf4aa81fd5f3f20ddd6984e9"}, key_hash: "sha256:a32df71f806144700bd1cc68e833184385c02b3d0925c3efcace09bbb489c44e", last_seen: "2026-12-09"}

	"sha256:a33af710210dd5b3130ce95646c85a773c7d71e494cb2c9a75baa4ab870f8025": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0052cf546d2f5c133dd8d2fc1d85147a78ecb6afa3f2ba008f12cc5256eec948", epstein_exposed: "sha256:3f7d84cfffe0324519d63a2eda073e549192a4da4eafdac78aa95a6611d5ff9d"}, key_hash: "sha256:a33af710210dd5b3130ce95646c85a773c7d71e494cb2c9a75baa4ab870f8025", last_seen: "2026-12-09"}

	"sha256:a34f2c2c0eb412931caa21aed7ef02dd07a7a3c6a3e0476f35558d1e2df54746": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e33ac814c4579a07bd5e92f3c2a2feb22861765f742ca4d2d2566dd6bf43ddef", epstein_exposed: "sha256:de01f7df47765678abe6a942f654e6510190373ccb2fe6b31a1a2dc7d89aec68"}, key_hash: "sha256:a34f2c2c0eb412931caa21aed7ef02dd07a7a3c6a3e0476f35558d1e2df54746", last_seen: "2026-12-09"}

	"sha256:a35134cdaf6c28abd0e0b1ea5949fe6aa0ebf7572ab2925ccc3ade0e4f12823e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8c3c4032c1d9ed6cd360a393266087e61bc612a0156d671b53e8d4da6ea1a86b", epstein_exposed: "sha256:6ee896bd963898b3a824edd7edc115c2c72fcc3a07fe5cf608551e40df0c06d0"}, key_hash: "sha256:a35134cdaf6c28abd0e0b1ea5949fe6aa0ebf7572ab2925ccc3ade0e4f12823e", last_seen: "2026-12-09"}

	"sha256:a35c7ada980d913ccdb8740a93ee68236b8f4ec61eb6355aa3196cfa137ef05f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7586de91b8a0ccb24b24f789d835039716bc7aed10496d103cac3a1cbe5a3d59", epstein_exposed: "sha256:eb217b4df290b032a8027929ccb3973d1996d705187dc09bc8c47254bb1fde4f"}, key_hash: "sha256:a35c7ada980d913ccdb8740a93ee68236b8f4ec61eb6355aa3196cfa137ef05f", last_seen: "2026-12-09"}

	"sha256:a36594dfdd3b4ed2164f7491eab5a8cf7155f24ac3ec0780fc1f346bddffd586": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9dd7e1579d5e555f5631c6a4c2d8812d91155c59d8fa9c5fcb9cfc93baca7812", epstein_exposed: "sha256:74a05d628cded3b2f008f1e49f12505a0052e53eaa51fc526d81d9a068ea37d2"}, key_hash: "sha256:a36594dfdd3b4ed2164f7491eab5a8cf7155f24ac3ec0780fc1f346bddffd586", last_seen: "2026-12-09"}

	"sha256:a38d638c266fb1430bcb29280a1f807fe686aa76beaed005e0df37c0bbcf0074": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:14b66b69f53f62cae545a8216516f41b0085c9c38f19783e6de92d2672927970", epstein_exposed: "sha256:8bd884c10eccee53802774f0151e20891acae527f8eac80ad80dcba7a5238464"}, key_hash: "sha256:a38d638c266fb1430bcb29280a1f807fe686aa76beaed005e0df37c0bbcf0074", last_seen: "2026-12-09"}

	"sha256:a4013cff4557e6b5736f7bb266953d4f68ac07d7d18d6e48ea5acd969d217e92": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4d87349efc5d6e05b6f98a6a1668ecc4e28fb96d0d373dda128eaf1521c315d0", epstein_exposed: "sha256:16bc6aad933eb794370c2da996c78efda1ace7ac14afa8c7ec09b4f10d31154a"}, key_hash: "sha256:a4013cff4557e6b5736f7bb266953d4f68ac07d7d18d6e48ea5acd969d217e92", last_seen: "2026-12-09"}

	"sha256:a4147914c0387a876a87a425faca166c2467ab92830d29dabee9d379828917f3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:cea0caded20c6dab153135586ae6f564b7c20b8d94490ce64b7e8fc970d92061", epstein_exposed: "sha256:3c268a25900cc39088da689be0694ddf43c35ead055e78b0b874b812500e54eb"}, key_hash: "sha256:a4147914c0387a876a87a425faca166c2467ab92830d29dabee9d379828917f3", last_seen: "2026-12-09"}

	"sha256:a45f3e49824b92fb5aa6bdcdb7ebc7c371db60410d01ae268db601965733cf25": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1437204a2b4c20bb59a05a8a24b90f854fcb6dd423add1807223efd2cbb759c", epstein_exposed: "sha256:48d951cbdd8f1325d5542d1367ac4983c703c6b080883bdd08cdceecc74bfb1e"}, key_hash: "sha256:a45f3e49824b92fb5aa6bdcdb7ebc7c371db60410d01ae268db601965733cf25", last_seen: "2026-12-09"}

	"sha256:a4638082d1151635d3b4cbea0dd3b37c1b2ca28965cc765acafc23c6d5cc8bb4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ce82e88b94d1577954f8006c41b4e8f5a1e38eaf4cbc83a872fac46b43e9af9d", epstein_exposed: "sha256:44fba88578e460bdee151214d472bb0ede2caf55c37d0804c0f5bfdca06cafb6"}, key_hash: "sha256:a4638082d1151635d3b4cbea0dd3b37c1b2ca28965cc765acafc23c6d5cc8bb4", last_seen: "2026-12-09"}

	"sha256:a46f82fb611fd6db7f8e0479d094e37218c5524e8007a294bcbfa748237c321a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a88c44b306380ecde9bc4b3b34264bc0fc6fa4c417d534cfb6454f287f8da4cb", epstein_exposed: "sha256:f00b7f08d8d6318c970735af32aaf10289af2d583cafabd9f6bcf75549fb8fa7"}, key_hash: "sha256:a46f82fb611fd6db7f8e0479d094e37218c5524e8007a294bcbfa748237c321a", last_seen: "2026-12-09"}

	"sha256:a506b4a6f645f69e17eb790a1ea13c1233b48893d3fcb3bcfe4ab1732d6e2dda": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4", epstein_exposed: "sha256:d2f58c0b358ed399d21966023884a84f472c70406ab799b79750982ca57669c6"}, key_hash: "sha256:a506b4a6f645f69e17eb790a1ea13c1233b48893d3fcb3bcfe4ab1732d6e2dda", last_seen: "2026-12-09"}

	"sha256:a5201207910d8d27f9c0aa27fb031b3812a92406a968914700a1099e46b8d31d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3fe5cad3306c521e1cbb5a089f0c72a740beef1da37857f16fdf324ba0a3b1c9", epstein_exposed: "sha256:96ea31dd99ea805a4f98c91057de92b3ce9b66de25aa8a6c46e0ad1f613e505e"}, key_hash: "sha256:a5201207910d8d27f9c0aa27fb031b3812a92406a968914700a1099e46b8d31d", last_seen: "2026-12-09"}

	"sha256:a52501f6e7e434d7ce5be27b64231f44ac34442b500dd27d8d43bc221c926f8d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f13e3dc2fa5f17670c38fcbdd34a8489abe9167a6db84439e9a29a3ef7633bbf", epstein_exposed: "sha256:a8446e20df189a8a28bf2f3b7cbb9b100bd56007c418bd71348238e680c29675"}, key_hash: "sha256:a52501f6e7e434d7ce5be27b64231f44ac34442b500dd27d8d43bc221c926f8d", last_seen: "2026-12-09"}

	"sha256:a551c007023101ec34f2596a8088994e715f9f2cb5016da0a79af0b81ea5bad9": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4a787c00d392a0fccdcb1d8299885ba96d259e205bc323265bdd90e21af91384"}, key_hash: "sha256:a551c007023101ec34f2596a8088994e715f9f2cb5016da0a79af0b81ea5bad9", last_seen: "2026-12-09"}

	"sha256:a5676be676df12391004e9461ff9139170c0ec63e507fbb0a80cddb613f2224a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:a5676be676df12391004e9461ff9139170c0ec63e507fbb0a80cddb613f2224a", last_seen: "2026-12-09"}

	"sha256:a584bd7a8678142c1f166e08cc0fc8e2ec9801d3068dce56f87de1aeb3921c89": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:77f0251cb0ed4085f48c288854eb03eb1a1a2dec6a52429e9be4177ea71d62c3", epstein_exposed: "sha256:9b5b8d9a14d9a6ed5037bed81549b2757d837f2178449f366db5098bc73d3842"}, key_hash: "sha256:a584bd7a8678142c1f166e08cc0fc8e2ec9801d3068dce56f87de1aeb3921c89", last_seen: "2026-12-09"}

	"sha256:a5b0d684f2bc4830581f65c7f8b85fa000939f23df84e9e49cefcdbfc15be496": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6d91ff99f5d82ee01f7a11212459f252de9bddf25e19a88420204f542cd5344b", epstein_exposed: "sha256:4ceea0624ee795ba0a20da03a8930120bd51f0eb79d6a4b2a5893056b3524331"}, key_hash: "sha256:a5b0d684f2bc4830581f65c7f8b85fa000939f23df84e9e49cefcdbfc15be496", last_seen: "2026-12-09"}

	"sha256:a5fd3d95d0c5a73201e6487df1f69b5cb826a62104e10e3e72f60a3fcfc72542": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c72b185cf6bd10c37ad9ede6896ce98cab225d5e15bb24f737b11480722dd88b", epstein_exposed: "sha256:a41d08d18353d6fc971bdb0544061b1b5142a638ba04fedc47a56bf81b084ac9"}, key_hash: "sha256:a5fd3d95d0c5a73201e6487df1f69b5cb826a62104e10e3e72f60a3fcfc72542", last_seen: "2026-12-09"}

	"sha256:a60d824143dd7239e7e7c66ccc6e4d632b140a8d2db78ecadd92a34bf75ca838": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aff4c3dd5222aaabe1caae1c0bd271443456f3c7045582aaa574aeb72f694942", epstein_exposed: "sha256:2b0e9758cfd755bdbf3f0d3e0a77dd21efb0f406ec22e964ffb1092010a661a4"}, key_hash: "sha256:a60d824143dd7239e7e7c66ccc6e4d632b140a8d2db78ecadd92a34bf75ca838", last_seen: "2026-12-09"}

	"sha256:a61c042c4ce630d58489603bf1fd281440e78de3cc14824fdb2519f161d333bf": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bcab22cbe0fc9db9eedc7ecf664b05dfd61315e176117465e500542142e346ce", epstein_exposed: "sha256:7c6b19e3b9a2a097319f84dccd6b11931693cef7b1728766630207e90cd2de7d"}, key_hash: "sha256:a61c042c4ce630d58489603bf1fd281440e78de3cc14824fdb2519f161d333bf", last_seen: "2026-12-09"}

	"sha256:a61dbb53810d882fbc1597f41fc4c9b663a0531c88804764343fdad8c4c94f8c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2e2bd4c1dfdcbfab6d0307ab6476a1f06bca9ff5bf0025f6f63b5bfc535b3bba", epstein_exposed: "sha256:242c516ae960718f15727c62af6a635b54777fd88d0fb57e4dbfa9098792bc91"}, key_hash: "sha256:a61dbb53810d882fbc1597f41fc4c9b663a0531c88804764343fdad8c4c94f8c", last_seen: "2026-12-09"}

	"sha256:a628f39266759cf1d82f37ba0160e2d29fd98053e7737e83756d27700231d1fc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:cf159f03ac73f655359b6f203717bb4213694336d1d4a732b2876ba9891a9585"}, key_hash: "sha256:a628f39266759cf1d82f37ba0160e2d29fd98053e7737e83756d27700231d1fc", last_seen: "2026-12-09"}

	"sha256:a66a1e156c7edc48fa63cba98b910fcc5eb24851053c16528bf739436e746eea": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:daaa90fc4c6cb2f70c5754cdf5cb70ce27130e275cbe85018249a38b6d9588f3", epstein_exposed: "sha256:7702f8bb077f5e70345f831f94ec0052909e187d2391fb978350c3ca6e74b261"}, key_hash: "sha256:a66a1e156c7edc48fa63cba98b910fcc5eb24851053c16528bf739436e746eea", last_seen: "2026-12-09"}

	"sha256:a6ae057c7a5fd6d5e7c676a8b5bd813c40bf8a1de4ad0415af13beb46d52bd13": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9deb396fcab55eabfb288883d2d26e88792a50a46847e63c26b40c54d968c9dc"}, key_hash: "sha256:a6ae057c7a5fd6d5e7c676a8b5bd813c40bf8a1de4ad0415af13beb46d52bd13", last_seen: "2026-12-09"}

	"sha256:a6deb0bc2ae09c540c2e4acca72fc4a01b277c9f6ed36998197136354d85e313": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b90674754cb8043a84b4c81eca5de99da9ef616b4d0bdf3706ebf9b50d0abc4c"}, key_hash: "sha256:a6deb0bc2ae09c540c2e4acca72fc4a01b277c9f6ed36998197136354d85e313", last_seen: "2026-12-09"}

	"sha256:a6f447a39feb5e0e3f0437dfce924dda512438f18cb81c207df2c7b565f33c13": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5315ba63297c68b9a904dc4b91d5fa3e7b1577fd95b3041f94daee42e6d7a2bd", epstein_exposed: "sha256:b0be83ab4fc5c641cb6eca35e3f824c3b7a9137a08474d0dad74baa9f874d681"}, key_hash: "sha256:a6f447a39feb5e0e3f0437dfce924dda512438f18cb81c207df2c7b565f33c13", last_seen: "2026-12-09"}

	"sha256:a71ebdeec3726ab6ea3d68e42f36e4cb83d909cfe86c11ff8ab35877f3727d80": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f80ff5bfcf94d3b08141af753e97ff1b0fb6c0d698d8bd6e9988da1fa77d80f3", epstein_exposed: "sha256:f023ae6c932775ca67cb9a48bdf678192b2323f4f59700e2c145f53df9ede9a9"}, key_hash: "sha256:a71ebdeec3726ab6ea3d68e42f36e4cb83d909cfe86c11ff8ab35877f3727d80", last_seen: "2026-12-09"}

	"sha256:a74b8bb99764f459cdf629a6a0718447f37fa399bc8e18787a64a4bdf386d6ec": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:a74b8bb99764f459cdf629a6a0718447f37fa399bc8e18787a64a4bdf386d6ec", last_seen: "2026-12-09"}

	"sha256:a7565c559f9ba000a972baa5fbd684730b3d7fe7a243b0e0a6c76e8977d23685": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:582e8b8d00f89d3298fceb16efec9f1ea9417218de82b01d3c063a5dcd4a8173", epstein_exposed: "sha256:2f720f9f742f9bea2159fba0fe0fc82bc318403a83186c6557412c5895ec9374"}, key_hash: "sha256:a7565c559f9ba000a972baa5fbd684730b3d7fe7a243b0e0a6c76e8977d23685", last_seen: "2026-12-09"}

	"sha256:a7590faed8ff198a6fb3230ccf96d25dddfe7ef30615aebe6c263cc7539562d8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d1a5f00b595b2c2139e986008404057d12dd4f91f3b09be3544b3a44a74e7b8"}, key_hash: "sha256:a7590faed8ff198a6fb3230ccf96d25dddfe7ef30615aebe6c263cc7539562d8", last_seen: "2026-12-09"}

	"sha256:a772f7d33d0eb1fd0521eb260a5b32e805585453968096347a1e57ef3a74f181": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:b3f00a01a4392c51d6a66ee1cd48f6241e265b3685122956ff9e139bf95c057b"}, key_hash: "sha256:a772f7d33d0eb1fd0521eb260a5b32e805585453968096347a1e57ef3a74f181", last_seen: "2026-12-09"}

	"sha256:a77588b25d1f8f124c034cab66869996769c201335cab3398f52bd1c68ac59a8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:39f8b3229a324efd0f324394511dba172df9cf2c1521c1770cbd90b871af860e", epstein_exposed: "sha256:3202a1e8c74fa7101e20ccba9137e25f6e3c1812535f890343050918523ef00d"}, key_hash: "sha256:a77588b25d1f8f124c034cab66869996769c201335cab3398f52bd1c68ac59a8", last_seen: "2026-12-09"}

	"sha256:a7aef9663d74f50a343f58baee5d8b42f7f0657149cc6b97edab832a8291141e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:759447a48ed940f0bbd13bc24f5d46e1317fc332bd0a87c77290b1003f6d3c69", epstein_exposed: "sha256:5c928346a312856ac4b79f576f42b1399324b725694e8900d32879c89e03fd18"}, key_hash: "sha256:a7aef9663d74f50a343f58baee5d8b42f7f0657149cc6b97edab832a8291141e", last_seen: "2026-12-09"}

	"sha256:a7b7d56c12f082e0372d62aa10e2fe21a41c74a24a990dd0a4672200c8d514fd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fb1b75214584225f9991d614e64516d650ae209e881bdec069450c1dd0235f9b", epstein_exposed: "sha256:151afb26c03abc856d2e11c3ee9a0ea94861ca552e43012453f375cf873a16ae"}, key_hash: "sha256:a7b7d56c12f082e0372d62aa10e2fe21a41c74a24a990dd0a4672200c8d514fd", last_seen: "2026-12-09"}

	"sha256:a8748f42c4544e2ceb0fd94b8f245c2a82f46ed3840690a5a10cf680e9b9443a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a6b1a007e2417ef0fb757489206a2cc7b2021e42c53eea7250ec0a05c8ea5d2", epstein_exposed: "sha256:5c380654a65884d051846b5cc1e44046fce1a2d89fd3d6cc9c86ec4a7046b442"}, key_hash: "sha256:a8748f42c4544e2ceb0fd94b8f245c2a82f46ed3840690a5a10cf680e9b9443a", last_seen: "2026-12-09"}

	"sha256:a887c65b3a9e47f27a67f2a7bd1d61f1f63b2c6fa16f3ead3f135119f642693f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ffcdce9601a5eb54a3b303913071f7676e77e9c4d657224cb2a64bcf05194367", epstein_exposed: "sha256:fc549efb785649652a012ca256462dd6bedae5d37d57caa6e767e33fad77078c"}, key_hash: "sha256:a887c65b3a9e47f27a67f2a7bd1d61f1f63b2c6fa16f3ead3f135119f642693f", last_seen: "2026-12-09"}

	"sha256:a888cdf9c776f9c425ee40981b684e9dc56185bfef7250c40365a6325c3b1bb8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:055ea4e80368caddab5ca4589689e941c386442a3c094ed63a549596bccbc9cb", epstein_exposed: "sha256:8d0fecb88e2110b0869a4d6805d64702f6765acf4fc5e62242617a3039bf8acd"}, key_hash: "sha256:a888cdf9c776f9c425ee40981b684e9dc56185bfef7250c40365a6325c3b1bb8", last_seen: "2026-12-09"}

	"sha256:a8ab315291962eb909f6772f67cad89bfc0abf65789680d79647324f6064ab49": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8b7d23acd0214595d93b9c07ada4846c0e8ca510ac92044aea49c0fb7e2c6d18", epstein_exposed: "sha256:feec4a6d3fd447c47b2287293f51b6f8c9c5c514a44e2dce2d2777062d6a2939"}, key_hash: "sha256:a8ab315291962eb909f6772f67cad89bfc0abf65789680d79647324f6064ab49", last_seen: "2026-12-09"}

	"sha256:a8b22d21f21dc0685f40c94ab21d767ccb3efb4929ae7ac1ea207a0c63dd66ba": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:529baeee59c46ba5ecd3bf6729a3606b053e679410799b578db46f5a0fefd1cc"}, key_hash: "sha256:a8b22d21f21dc0685f40c94ab21d767ccb3efb4929ae7ac1ea207a0c63dd66ba", last_seen: "2026-12-09"}

	"sha256:a8d4aa92522debf441e3b6c53b0292a2d0702baa782d789b196a61397441ce7b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9c7dc47b0d462d0a27fb3570d354945a972ace1d430e30fa627f614eb3806a7e", epstein_exposed: "sha256:8ed797043980a0bebfc0b91936c60ae1c415bc20cbaef9f4f0395405d9e71f15"}, key_hash: "sha256:a8d4aa92522debf441e3b6c53b0292a2d0702baa782d789b196a61397441ce7b", last_seen: "2026-12-09"}

	"sha256:a8f94cc0b0e8041d096e60998f35353b1f9838b15f15ecbaf4907b7b9cace53d": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:eea2c4ad2eb79d9528cdda2e22b7f2e8cf1ecb89484a1fdc2e3be4b139f9f11f"}, key_hash: "sha256:a8f94cc0b0e8041d096e60998f35353b1f9838b15f15ecbaf4907b7b9cace53d", last_seen: "2026-12-10"}

	"sha256:a8fc0384e67727643368b7bd737bf4fa9830617b4fdd76615f76eb81a34b4a61": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b43647b95de0a3c2e041d20a575ab8ec0953a2533ee372445c2088cd09b62d6", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:01474b1733fb7dfb6602649b9fd6961d440d067ec2076c7fffe74ad1f28f3ced"}, key_hash: "sha256:a8fc0384e67727643368b7bd737bf4fa9830617b4fdd76615f76eb81a34b4a61", last_seen: "2026-12-09"}

	"sha256:a90426cff701e1ce9156f00ee5e45022b89a612f792c0eef8d36c1be34e36a3e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1c865c691378e299d53a5fcf0d3941b6371ecfb9ae4eb6195917939b500f3e07"}, key_hash: "sha256:a90426cff701e1ce9156f00ee5e45022b89a612f792c0eef8d36c1be34e36a3e", last_seen: "2026-12-09"}

	"sha256:a92d3fb09b009c402a0f981cd682ca62306b71e05e51f406f11a4c0dd112f939": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c09042d876881c70a2f68092403ae49246c189187588103ca5010f7888a90b18", epstein_exposed: "sha256:63d6d5c0ab103f49bafff0e496565928c1445e8980aec7bf539919eace8dfd88"}, key_hash: "sha256:a92d3fb09b009c402a0f981cd682ca62306b71e05e51f406f11a4c0dd112f939", last_seen: "2026-12-09"}

	"sha256:a94371e21f8e6a36dfc08b38e1df2b7f0cf65fc32380040fc3d51967d1635350": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3eff8e9e8500b5c3217b2c54caa0ce7748296ce3c2f4ca924c381ba08f0b8b18", epstein_exposed: "sha256:3087867f843c6016fc0e21689e396ff2055a61495368260993855efb48471e53"}, key_hash: "sha256:a94371e21f8e6a36dfc08b38e1df2b7f0cf65fc32380040fc3d51967d1635350", last_seen: "2026-12-09"}

	"sha256:a95afe82cb49c4f6eea666b566c03930aa9190d258a01ad6094e85471759811d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b3461598ac43cd249abd120fea7bbe38f3b236fb36884f1c09cd1fceb1f654b9", epstein_exposed: "sha256:43370d5e5cac4ed9cc01259b5876ffbce7343e796e0884b8024d88b384558db5"}, key_hash: "sha256:a95afe82cb49c4f6eea666b566c03930aa9190d258a01ad6094e85471759811d", last_seen: "2026-12-09"}

	"sha256:a98ed25538c11d086a911546a88dbe3a0339db6a11f75416cf5f355b85b7e97a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:000e964f6fc94ae7016e250f7dafa671222f85b9d9ff8a002bfb712b56df1d97"}, key_hash: "sha256:a98ed25538c11d086a911546a88dbe3a0339db6a11f75416cf5f355b85b7e97a", last_seen: "2026-12-09"}

	"sha256:a9b52fc6bc734bacd02dcac2afa45d5ca84dfefe200881b190340344d19c928a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4a0748cb54ff1255284500e7ea563569ebc053311c4c2a4ae484372d337fbfa5"}, key_hash: "sha256:a9b52fc6bc734bacd02dcac2afa45d5ca84dfefe200881b190340344d19c928a", last_seen: "2026-12-09"}

	"sha256:aa6ae1c253861bb8a7931d5124427f3e36f6a78d3eb849a5cc00a427ebee685c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f7eb0acd1cbf178d1f9665b60295887200806ee664a37de09544ae48326eacf2", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:19d66c8aa65ed9fcf26a647a9ad65d3f947926acc39ecd1415e95fee7c7ebcb9"}, key_hash: "sha256:aa6ae1c253861bb8a7931d5124427f3e36f6a78d3eb849a5cc00a427ebee685c", last_seen: "2026-12-09"}

	"sha256:aaa617fb98de598c3d4d6d18fa9ff95e3bf23697039b1dd33f7188b2fb248324": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1c9b0458141d1e1be9ecf92af7a5ba2bba5a8cbf9bae78ef3dfe78d3313106f9", epstein_exposed: "sha256:3fbc330144b0fd85b98d346e49ca1a1542c6418843f1ee51ed932ebeac98ad28"}, key_hash: "sha256:aaa617fb98de598c3d4d6d18fa9ff95e3bf23697039b1dd33f7188b2fb248324", last_seen: "2026-12-09"}

	"sha256:aab16665fef59c9c386565d8de917b21821c5f65af0a322960c67255a7305936": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:db7853ed148fdc93a5abb625a9dbb5016e3c25fc189bcb4cb41243d183b931a1", epstein_exposed: "sha256:411fa2e674ca3da87a401c7c72196e364c7b234650a114d1b69ec5f463220210"}, key_hash: "sha256:aab16665fef59c9c386565d8de917b21821c5f65af0a322960c67255a7305936", last_seen: "2026-12-09"}

	"sha256:aac82976c4613553a1e7cccae8fcf114ba4ebd3dc0221c75674576773c72a081": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c3d0332dd304215e9bc2610469442c2d8a913b06a09699a7bc7cdcc91923c5ee"}, key_hash: "sha256:aac82976c4613553a1e7cccae8fcf114ba4ebd3dc0221c75674576773c72a081", last_seen: "2026-12-09"}

	"sha256:aae8c123af2097874b9fa412a03aab92a56d1b19931e84913a52961eab587c8e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:bfa4013f2580bcc8b807c524dfc1f45ce12187f25beb5f7bbb86d5632e33edd8"}, key_hash: "sha256:aae8c123af2097874b9fa412a03aab92a56d1b19931e84913a52961eab587c8e", last_seen: "2026-12-09"}

	"sha256:ab990e98a7d4da8587dba5f41bb3d3111bdd1ffaca69f8a7c49177f522e8ac14": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e92af1e219329bfad07101a587ad89fb13ac26c3bfe3942c725256b54b5a7250"}, key_hash: "sha256:ab990e98a7d4da8587dba5f41bb3d3111bdd1ffaca69f8a7c49177f522e8ac14", last_seen: "2026-12-09"}

	"sha256:abe1319ca939088fc177348734ab98e75470b9066abdb1149cc80e74f2bf37ae": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:a0f6abf727ffd065859cd9890541640efa9fb8f41de06a3f6c28f68888e7b080"}, key_hash: "sha256:abe1319ca939088fc177348734ab98e75470b9066abdb1149cc80e74f2bf37ae", last_seen: "2026-12-09"}

	"sha256:ac0607e1dc29ad72b96378a3463185f742e4c099fc3252d4eed946982b6846b6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:d4154196501714e6720be4713e2159cd8b92b25a4235dd1e48819521255fb22e"}, key_hash: "sha256:ac0607e1dc29ad72b96378a3463185f742e4c099fc3252d4eed946982b6846b6", last_seen: "2026-12-09"}

	"sha256:ac17325c78c8bb9b358f90c94a515316a73a3771b7ffec801f68ad67aa6fcc98": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8", epstein_exposed: "sha256:5a505c49142f241bf7cf879a7d57ca1ede7d777d85b0d223d1f893db5d48d193"}, key_hash: "sha256:ac17325c78c8bb9b358f90c94a515316a73a3771b7ffec801f68ad67aa6fcc98", last_seen: "2026-12-09"}

	"sha256:ac3097d465b433a84907496b0394d41af2a08ac066601c90aac4c436dff8db86": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e3dc998fa00da76855e952b98bd62253b15444137e99d3a7f6732b5aa3bba3ac", epstein_exposed: "sha256:a287a0f3502b1ad912aa8e305046435ba4399aeab6259e1c501c04359eb0ca79"}, key_hash: "sha256:ac3097d465b433a84907496b0394d41af2a08ac066601c90aac4c436dff8db86", last_seen: "2026-12-09"}

	"sha256:ac341a98b6a30e786650b033da0c1d46bd593134e07a9afe2694bea78606d1bd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1448cc72d1fa8098ec6b0ed0299e4dc90815c35817b96f6acaf409ae140fbfb7", epstein_exposed: "sha256:99edc6aaf13a98e408e1a771a4fb043710ee36c43b562ba4c4c5dbe04bcb30c3"}, key_hash: "sha256:ac341a98b6a30e786650b033da0c1d46bd593134e07a9afe2694bea78606d1bd", last_seen: "2026-12-09"}

	"sha256:ac7200b06ffea612336472e6e7b4dea7e9e4da53b8a011d9ccf1f2ba96c8747b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3f641073955e40fac34f6f0d03f375a75b89a6a3baa5ccbec7b1bdcf51b715a5", epstein_exposed: "sha256:088b24f43dc13bc7a366d323431a1ba54e5f496f36fad15f9db13a876fa8c70c"}, key_hash: "sha256:ac7200b06ffea612336472e6e7b4dea7e9e4da53b8a011d9ccf1f2ba96c8747b", last_seen: "2026-12-09"}

	"sha256:ac996970721bd501f5a541b8bd7731c6e28d7a7dd21dd7a3dd9839be3b140ff7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b2c085aa7db597cffaa10124f9f515ba7b9dc2ba0d57adbdcc02c0ca0ceedce8", "doc:house_oversight": "sha256:14dbf162be46c8644538c5daa455c0268fc0651b96ada0dcf262477571d9b00f", epstein_exposed: "sha256:1955670a1de3028bbdedcf6dc09bc3a97333e9fa13079f5a1d686ef64a6d38a1"}, key_hash: "sha256:ac996970721bd501f5a541b8bd7731c6e28d7a7dd21dd7a3dd9839be3b140ff7", last_seen: "2026-12-09"}

	"sha256:acc1f86219de09dbfcf7a6be81847fc9007768fad824e7f45747ba47edbec2fa": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b7f7872ab8ec9c2f5caf8e86626dc1cb6f5e74e0de82351d30a59ef76537f9da", epstein_exposed: "sha256:abcd8646fee1ac4da2371cee01a235dc2ff7b78ef18a789c891702613861c9fa"}, key_hash: "sha256:acc1f86219de09dbfcf7a6be81847fc9007768fad824e7f45747ba47edbec2fa", last_seen: "2026-12-09"}

	"sha256:ad46bdfd3ad7ff53fa0cb376a4d73a23288992fcf6dd3145a38096685b759b1d": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:ad46bdfd3ad7ff53fa0cb376a4d73a23288992fcf6dd3145a38096685b759b1d", last_seen: "2026-12-10"}

	"sha256:ad54486eab71645f3084e0c6d691e320d82f1cf7303824278994b7b7ca6d8ab4": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b9bb17f602c398221ed80f4c758eb37da0916dd3252cf118a9e8722c485e8bc9"}, key_hash: "sha256:ad54486eab71645f3084e0c6d691e320d82f1cf7303824278994b7b7ca6d8ab4", last_seen: "2026-12-09"}

	"sha256:ad61fd04f626e997b3844244c029f6ff1967f252b688fdeec00f5d7fc96b16fc": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:d3fe49131d9e0963f8afc83233e0c41a9858c0674d819a008b34c7cf7617ef06"}, key_hash: "sha256:ad61fd04f626e997b3844244c029f6ff1967f252b688fdeec00f5d7fc96b16fc", last_seen: "2026-12-09"}

	"sha256:ad6909c6c7281cdb1cd520f336489796f9a6de0b5c3a223d10886b8d5ade23b3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e794a151ec9977db372bfe1be23b5c658355938e61c7023ebc0441bcc74535ff"}, key_hash: "sha256:ad6909c6c7281cdb1cd520f336489796f9a6de0b5c3a223d10886b8d5ade23b3", last_seen: "2026-12-09"}

	"sha256:ad7603605d39384d4025051cfafc25e08ce9c451b334efaf3a18c60b473cb276": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:15c5791bb2e0c14b1320e3f7eac066dbb736f66d1282f8278cc6a7d2b5c612c2"}, key_hash: "sha256:ad7603605d39384d4025051cfafc25e08ce9c451b334efaf3a18c60b473cb276", last_seen: "2026-12-09"}

	"sha256:ad83e43a046f1ee3cfe32382154e9e89a0e9c40ad1d33d35be2e3bce30573be6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:66d19193ff242106a68dd8f1d8649e06871ac7d332fa590fcd7c5ac23abcb0cd"}, key_hash: "sha256:ad83e43a046f1ee3cfe32382154e9e89a0e9c40ad1d33d35be2e3bce30573be6", last_seen: "2026-12-09"}

	"sha256:ade12e7278f01072df3b1f93754bd3fd9ff61070524a2cc98c5b28a3960c62d9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:460908eda9e4260d2d02e6db81fa6c03d8b36b19976d1d006bb64a459f53c68e", epstein_exposed: "sha256:7440b2ba1afebf2e8ec87ef7a0cfbc9eb9ebcf4dcea3e5b77b26737e10c252ac"}, key_hash: "sha256:ade12e7278f01072df3b1f93754bd3fd9ff61070524a2cc98c5b28a3960c62d9", last_seen: "2026-12-09"}

	"sha256:adf81919dc65e4db8b204d8772c9cfe801112e2595f751a297fc374a205099ea": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4", epstein_exposed: "sha256:ec58e8f0b8f015fb51cf23871e5ff6279d4282a568e08c83ae8c0b2651e4a83d"}, key_hash: "sha256:adf81919dc65e4db8b204d8772c9cfe801112e2595f751a297fc374a205099ea", last_seen: "2026-12-09"}

	"sha256:adf87d41e0b6b40e91b9755edd7d9aff6177e5aaa9fd777d63e525a50109c059": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:834190a02163d2c533b31258f0b38dc48f306062af6d9622cefc1f167822f93d", epstein_exposed: "sha256:344e9ecb5a23077056db359958c6a68eacd13fc9e97e05129edfb35b6fefcbaf"}, key_hash: "sha256:adf87d41e0b6b40e91b9755edd7d9aff6177e5aaa9fd777d63e525a50109c059", last_seen: "2026-12-09"}

	"sha256:ae1738239d4eee0ca44047c87263ba7bc8aff5ff45fa8be9c348faacb8c9b2b7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fbf29944e48f66370287bae3782d4bf59a073bc2f32ceb2c5b7c0aeb22291b5f", epstein_exposed: "sha256:5a14e10dc0a2df97327a9db100f1cbc0dd2fd800e878686e138056eb0cb0c76d"}, key_hash: "sha256:ae1738239d4eee0ca44047c87263ba7bc8aff5ff45fa8be9c348faacb8c9b2b7", last_seen: "2026-12-09"}

	"sha256:ae35203623ccd441c9d1c6e6a818450a21a3aa353282378e49f158d14a2278c5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a59528d5fb962b7f9cc54038a3f9c9f7e3513c4871e019a5427308e821dc9c7", epstein_exposed: "sha256:2ef8958d406a76ca772e877d52deef43a360f205254822a661fdac1a6209652a"}, key_hash: "sha256:ae35203623ccd441c9d1c6e6a818450a21a3aa353282378e49f158d14a2278c5", last_seen: "2026-12-09"}

	"sha256:ae783002a4d4ed0577c574d70f5f61a7296858fe2a94d21d64f6b22c5d508ccd": {status: "rejected", reason: "spelling variant of richard_kahn", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0d96c2654e29b926faf16b1faba9830b139247fef61f9862fe25db9c52dabae8", "doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec"}, key_hash: "sha256:ae783002a4d4ed0577c574d70f5f61a7296858fe2a94d21d64f6b22c5d508ccd", possible_duplicate_of: "sha256:02016652303bbd772852b08ac617d463126c28f531d5cbfb703bf40cee12dbe5", last_seen: "2026-12-09"}

	"sha256:ae9710d9a24a329d1feecad42e9f8c75576d5365fb7e3335686459cfa80c1800": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:118dfdb55ec15073e3a0b3bc2564556df75039fffa3bd7783007be24fefef177", epstein_exposed: "sha256:c085935f10eca2ad7b84087826571c36a7c585d925dceb45ef84790234ea5736"}, key_hash: "sha256:ae9710d9a24a329d1feecad42e9f8c75576d5365fb7e3335686459cfa80c1800", last_seen: "2026-12-09"}

	"sha256:aee5f839da7fdcb00121cc1f774ed9dfb5c507ce51c053060bc5539e95ddfc39": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", "doc:house_oversight": "sha256:94fd939e0e36bb2e1dd493f9cd0cd9e57996eca8bee5e4aa70a1339f20b3644e", epstein_exposed: "sha256:53bd14a87eb95801d2624870ded09edafd6706125c6b5f7c06ffe0d11d6a851c"}, key_hash: "sha256:aee5f839da7fdcb00121cc1f774ed9dfb5c507ce51c053060bc5539e95ddfc39", last_seen: "2026-12-09"}

	"sha256:af10a76b24edce8db1960c1ca282b36e9c7626c43c03c809f9646717ed7a4ef4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f51268b41222b55812fc3223f47989b8678e4fb29612070f13abe27b46d9762e", epstein_exposed: "sha256:ee87a1f5017b3911e63c7da83d12d58ec02143105915e30a02df9ead5f4314b8"}, key_hash: "sha256:af10a76b24edce8db1960c1ca282b36e9c7626c43c03c809f9646717ed7a4ef4", last_seen: "2026-12-09"}

	"sha256:af76e88ffae5c650b27a85944564dc3845d8614e1199d87a3a58e6e5374521dc": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:af76e88ffae5c650b27a85944564dc3845d8614e1199d87a3a58e6e5374521dc", last_seen: "2026-12-09"}

	"sha256:af893774e7867006d5db0be9ed8fa96c99826ad76ed72b6d4ae781f1a9034956": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6fd5ead203e7d40564cc9353b0cb686ef7301c44c02ee2077ff77ea05434c89a", epstein_exposed: "sha256:1eb4682aa3def63ecf07701b1b8a26b40cfa9ccb5325c7328c7f686e5a2a006b"}, key_hash: "sha256:af893774e7867006d5db0be9ed8fa96c99826ad76ed72b6d4ae781f1a9034956", last_seen: "2026-12-09"}

	"sha256:afd7d16d47c2e7e99a6f3417e895606b1f82b7f5f44256a468aa3caa31449080": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:95f0d990f69a77500eeb8372bab23ae93de35bd5abc7ea4cba28724c1aab88f1", epstein_exposed: "sha256:69333c962a6a0f3e715454750a1068d3a75e0bb00985b9bfed6a5cd1a29c03f3"}, key_hash: "sha256:afd7d16d47c2e7e99a6f3417e895606b1f82b7f5f44256a468aa3caa31449080", last_seen: "2026-12-09"}

	"sha256:b009153bfbcafc0e51696718fe47f13e01bfc23b1660d337cbbfe5a94a179bc0": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:b009153bfbcafc0e51696718fe47f13e01bfc23b1660d337cbbfe5a94a179bc0", last_seen: "2026-12-09"}

	"sha256:b05d3cb58970a85d432035964e7d0c5ed262a9f40ed05bb09b813e951e458c83": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8ae6547989c96f16826e7b0bd6e0f854a6120c57de7671403c1a07097390a22f", epstein_exposed: "sha256:4114cb8ab4caf02bfdde6e68d3a2560d949a4258fd94a4c617ebdb1e505d75d9"}, key_hash: "sha256:b05d3cb58970a85d432035964e7d0c5ed262a9f40ed05bb09b813e951e458c83", last_seen: "2026-12-09"}

	"sha256:b06823a157e7f8cf6f613ec2584f1ba6538050592758fa305403a08796be7a79": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ccbb8325e4aeddbdcbd796ef31a06cccda5dc8c8c57780e11d4396f856dbe2bd", epstein_exposed: "sha256:dbab0ff300daf0bd5038f83f02220603c36ca33fc8dff145a32a65ccf38093a4"}, key_hash: "sha256:b06823a157e7f8cf6f613ec2584f1ba6538050592758fa305403a08796be7a79", last_seen: "2026-12-09"}

	"sha256:b08261eb8cd2af728ca00d9dfef157930668a52a69d860434951839f0d69c34e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5c7e47c5343ff703dbebc2a99e3ce1de944649af3b002bc0fe3a5069cd6f6342"}, key_hash: "sha256:b08261eb8cd2af728ca00d9dfef157930668a52a69d860434951839f0d69c34e", last_seen: "2026-12-09"}

	"sha256:b0849b2a4f23a39ece3253c9596b197933b6974880a5e8c4ee833b578d72ca6e": {status: "rejected", reason: "spelling variant of peggy_siegal", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fdcfcb0ea22174dbe67303e30d06933cab7d8613d604b1d814f2e2a95ffd7bd1", epstein_exposed: "sha256:b97e17c273779fd3d1b7612f93c027b13c59da9c3d536ade848347d19b6fa4a2"}, key_hash: "sha256:b0849b2a4f23a39ece3253c9596b197933b6974880a5e8c4ee833b578d72ca6e", possible_duplicate_of: "sha256:a19452f762f02144368a7f7e25fbfeba0d88bb4d433019ee3967882cbec56051", last_seen: "2026-12-09"}

	"sha256:b0ce398d69791e6da2ad1e1f864627cfb04b2130d9e7a47c2b7258634ff52f86": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:4ec8127a82464c3b135b70336628b746c7204bf6c1caee184955681ad442cb84", epstein_exposed: "sha256:756040c4db4bd761fb0650a494659beff955a2df30f532b6ef34b7f28395d532"}, key_hash: "sha256:b0ce398d69791e6da2ad1e1f864627cfb04b2130d9e7a47c2b7258634ff52f86", last_seen: "2026-12-09"}

	"sha256:b1189edaed394eedefa7747d8a077d7b017a33bf86fed37bb2e32b454e799d16": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:5286b0fa1680e77d4db0ded046083d10c15c3b48353b4161d7749ea698759fba"}, key_hash: "sha256:b1189edaed394eedefa7747d8a077d7b017a33bf86fed37bb2e32b454e799d16", last_seen: "2026-12-09"}

	"sha256:b12ee311d2cd077d36f1e4b85dc6bebda2587ca58804a59dd1b28e0b2296c17b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e0f5b976c262d938d4c98d948d9331afae0851f228c7157ce26c4821c18618a1", epstein_exposed: "sha256:040e78fccbe963e67353ddbfc2e6a42add4ef121d7dc0f4fb9ef230b50c37cc9"}, key_hash: "sha256:b12ee311d2cd077d36f1e4b85dc6bebda2587ca58804a59dd1b28e0b2296c17b", last_seen: "2026-12-09"}

	"sha256:b15071330cddabde8a1675696c293218a19e9beb82a3e97af4971276503b25ca": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6280804dc758525f822663f48eeaa0ebb6fff7142d6875788cd9d695cda1ee59", epstein_exposed: "sha256:b9967628e326cd63b2f7c59b41a8eedca1b2ef1698dbb98d1536aea876eea522"}, key_hash: "sha256:b15071330cddabde8a1675696c293218a19e9beb82a3e97af4971276503b25ca", last_seen: "2026-12-09"}

	"sha256:b15140425579bcd1dc300b0c82167a9cd7dbb35a0b2933d152d16c02eafc362a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e70a7ffe21b109b65ca3580e4d4ef5245344797031c3e1487cb5be5649ff9144"}, key_hash: "sha256:b15140425579bcd1dc300b0c82167a9cd7dbb35a0b2933d152d16c02eafc362a", last_seen: "2026-12-09"}

	"sha256:b18400ec8dd61075be373675c7e5da17df78154772cd7bf5c75fcc1dcf1292f3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:872ac4189389c2698eed190a5e4e29e51bc0e97abc73c1d68e23ce6e2463cfd3"}, key_hash: "sha256:b18400ec8dd61075be373675c7e5da17df78154772cd7bf5c75fcc1dcf1292f3", last_seen: "2026-12-09"}

	"sha256:b1bae7d109d5b990dc4c690e5595179ca216409cd860f4c5a94fcd8268375c12": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:22ab65f0fb19bf81a3ac01b82a211f0c6ec92ddaa020c78780b5597b15bee9fe", epstein_exposed: "sha256:46ee595d2ea8224923ef289c1c1c46e60687d23d4fabd2f8eb8ddd2a851b68f2"}, key_hash: "sha256:b1bae7d109d5b990dc4c690e5595179ca216409cd860f4c5a94fcd8268375c12", last_seen: "2026-12-09"}

	"sha256:b234b29508ef7a5516acfe25217940b7a259580a43a508a7d9cded5cdee257df": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3791e456b64664d7757ed1a3adbb4da56c8c526898a81424589d06b7e3b16690", epstein_exposed: "sha256:1122c397e7685ef7b52e7b7ad8a3e5308b0455f86820e326aaa0f484b513ece8"}, key_hash: "sha256:b234b29508ef7a5516acfe25217940b7a259580a43a508a7d9cded5cdee257df", last_seen: "2026-12-09"}

	"sha256:b281c991778f019d56d020cdf9e190f76519baa32d8f7af98f383f1bb2e6d67a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a5c73b14fae62cb7402cf163ca0acd6ac5617743f99e51b64565536b9199a7b3", epstein_exposed: "sha256:01fde62bea204ba02b221befa0c7a3322692585d219e2c45b5ac4e0f0701f145"}, key_hash: "sha256:b281c991778f019d56d020cdf9e190f76519baa32d8f7af98f383f1bb2e6d67a", last_seen: "2026-12-09"}

	"sha256:b28a842d3ef0951359fd8c4a0af23784e7f36b609a976fd77fe218d0ef896a93": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b26abb4335e924bd71ee6595989042a915351a0773126f7f0f37b7e2e44b0c2b"}, key_hash: "sha256:b28a842d3ef0951359fd8c4a0af23784e7f36b609a976fd77fe218d0ef896a93", last_seen: "2026-12-09"}

	"sha256:b29f0f1f868a7b5a261bae930bd4f712417d8fc0ed45a3cdea774972b1d8b4e0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:c1d2699cba9fd015f7a75d55a93d621167172c8dfd7b39fca9d04807be71d18f"}, key_hash: "sha256:b29f0f1f868a7b5a261bae930bd4f712417d8fc0ed45a3cdea774972b1d8b4e0", last_seen: "2026-12-09"}

	"sha256:b2a50c27513aac772a018c77951170cc1c1283e81d5c38ebd4f629da95b1acfb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f0be6bab962931a340fd00147ca93fb6816b4fc8761e582cb1551d903df5c0d9", epstein_exposed: "sha256:0449ab31729e3b476a47dd2dcd0f4eee99d6cf6d9f352f03840c6949a97b6f82"}, key_hash: "sha256:b2a50c27513aac772a018c77951170cc1c1283e81d5c38ebd4f629da95b1acfb", last_seen: "2026-12-09"}

	"sha256:b3073c939191c77b49b8c68e44e806c8327a11c3cd14a3c05c6660b1dc9f87f7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e2485d174882c6e13f0d533a83873cf7b1b67819d8c1e5771e69605a40ebfb47"}, key_hash: "sha256:b3073c939191c77b49b8c68e44e806c8327a11c3cd14a3c05c6660b1dc9f87f7", last_seen: "2026-12-09"}

	"sha256:b38e77c094ce629266730e274a55dc7578d03940f9bb501b0faa238862d9dd2c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e88349667a9351ae3dafa8a8e9c9444d5a4f9510bfc1a8f793f8727709159f9d"}, key_hash: "sha256:b38e77c094ce629266730e274a55dc7578d03940f9bb501b0faa238862d9dd2c", last_seen: "2026-12-09"}

	"sha256:b393b3bbb60a797e5b9208e97330e1b3ac42fd6979825e6beebcdcea82dd7d56": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4806e807ac89197996599f884ccb8074fa81733b07450d0060fad1b43873e71b", epstein_exposed: "sha256:7f1af74c4cac4521a6940eb23b7f6e60e8018af0919fac91185c33045540be92"}, key_hash: "sha256:b393b3bbb60a797e5b9208e97330e1b3ac42fd6979825e6beebcdcea82dd7d56", last_seen: "2026-12-09"}

	"sha256:b3ae5d09f31b6204ab5b413ec46724bc0316b7bd41e488f4f393360633d65224": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:272c91ba80e3ee72f544a2c7175df3305390ea082da743c771120193e35faf81", epstein_exposed: "sha256:eeb065bd2426bd797dfaa35e6c3291cd015d18d0a1fcb4922f9bd07063db59b2"}, key_hash: "sha256:b3ae5d09f31b6204ab5b413ec46724bc0316b7bd41e488f4f393360633d65224", last_seen: "2026-12-09"}

	"sha256:b3e63d89e2bef67a99f236ee67754cee2f66c6ca0e418248b83f4712edbad975": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:90a4bd9a75bfd8e1ce2a957a379cae69a04de92513964f805d62de6fcb1e97dd"}, key_hash: "sha256:b3e63d89e2bef67a99f236ee67754cee2f66c6ca0e418248b83f4712edbad975", last_seen: "2026-12-09"}

	"sha256:b3f4636e4454970ebf4f7bdf8c5e6f2a83fca8b59b8f82feca99377f1ffb48b2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:cd3adb97a50878ca9bf6c3fdbf6cf7f5c70d248b939bff235b27edb9a8fdcb78"}, key_hash: "sha256:b3f4636e4454970ebf4f7bdf8c5e6f2a83fca8b59b8f82feca99377f1ffb48b2", last_seen: "2026-12-09"}

	"sha256:b3f8f6936f525ba5f922c041d7d9a2b780a3a384def929470f0758c5d6abb117": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5b53d050e66484f47cc6d589b535c873bf9ea6e81722d6fb8eaf0b6d0464a789"}, key_hash: "sha256:b3f8f6936f525ba5f922c041d7d9a2b780a3a384def929470f0758c5d6abb117", last_seen: "2026-12-09"}

	"sha256:b463343a53d177584420d2a96cc89b2001253210e4f0317904b42778680f6a80": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:563971c9b3ac7316596d68b70db91c4009dfa3f8c2b3430789f891d861e4f84e", epstein_exposed: "sha256:39ea5fee0041bea4d663bced66da132d717c3acbcfe5781d862214916372fcf9"}, key_hash: "sha256:b463343a53d177584420d2a96cc89b2001253210e4f0317904b42778680f6a80", last_seen: "2026-12-09"}

	"sha256:b482fac3634378962c31caf4a2435223db06147f80635105b5fde2352484ce5a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:b482fac3634378962c31caf4a2435223db06147f80635105b5fde2352484ce5a", last_seen: "2026-12-09"}

	"sha256:b49beab8fcb9d7879783aed295fd258204567122b4e07701ad1b6f4b59d2727b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:072d45dcf83d7538a52918e98f2294ce6607e26783b39653223890ae9a736ed8", epstein_exposed: "sha256:8d4bc735cc3234de8ad3dd7068284ec0978cf64f14da3aed58685df8bdf1b884"}, key_hash: "sha256:b49beab8fcb9d7879783aed295fd258204567122b4e07701ad1b6f4b59d2727b", last_seen: "2026-12-09"}

	"sha256:b4a0428b337c066a6794736b248f4004c834c3616adcc5809362659679ffe0cb": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:b4a0428b337c066a6794736b248f4004c834c3616adcc5809362659679ffe0cb", last_seen: "2026-12-09"}

	"sha256:b4a7da9d51201be44e7ee63bcda3fda7b1a3056effff8f0bb382178691735c2d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9d0a6f574ed0dc05bbc1b01f32903ce19274b763204b4987fdc52839c1ff94be", epstein_exposed: "sha256:2023440c08ee7e91e5d739af34d638068575852b447555a1640ba951e5123859"}, key_hash: "sha256:b4a7da9d51201be44e7ee63bcda3fda7b1a3056effff8f0bb382178691735c2d", last_seen: "2026-12-09"}

	"sha256:b4b8c4b9565c88080ba455f28c5c0fd7f4551409872973138e76445e0ab51b26": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d4818e0a1a663df00c300568db8422fc50327dc608008b650255ecaa96d55cc0", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:720b6446ea65a02e5ea4b4bccf0d85a56e22333e99780cfbaa4e7d9213481fa8"}, key_hash: "sha256:b4b8c4b9565c88080ba455f28c5c0fd7f4551409872973138e76445e0ab51b26", last_seen: "2026-12-09"}

	"sha256:b4beff593df45ef77d2c80b1321fdf21757e875e1e61e73384f14bf4b93ecc27": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:92a24df7c45155e9f81c950d70b4a8a7317ba807780572d216f41892c3346f66", epstein_exposed: "sha256:b6c02042a10c3ed74c734c98873651fbf03ec43a8c0576d64e05bce6722847dc"}, key_hash: "sha256:b4beff593df45ef77d2c80b1321fdf21757e875e1e61e73384f14bf4b93ecc27", last_seen: "2026-12-09"}

	"sha256:b500a6b7400568d11925f6147fe81479851f685f15874e48e73857a8c91138c7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0e6954340b0425d3b7cb9ee69c37cef8dca5048984ff975e52b5e2aafff4884c", epstein_exposed: "sha256:3d515009a590e1993872e81883a5c3f7851af174f717c040b106a4ae5e74a0fd"}, key_hash: "sha256:b500a6b7400568d11925f6147fe81479851f685f15874e48e73857a8c91138c7", last_seen: "2026-12-09"}

	"sha256:b513575c51b4b39935bd24133991deea6c653bda3287f51f4c38f77fe86cc989": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3fc349ea792b221e75f399bfc114ced08c7d77fec0d77703e49fb4a117e8c391", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:adc40b3c52d7f3c5977f53e25cf9f2b693dbbf82c8369f94a2d6c27c7bc171ae"}, key_hash: "sha256:b513575c51b4b39935bd24133991deea6c653bda3287f51f4c38f77fe86cc989", last_seen: "2026-12-09"}

	"sha256:b529483c7064a380e12cf0fa91ce72ad38bf5aacaf55f853deddafc4d4d9bfc1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f2046968c8ad2d7a491141c61a6d79bc1ee924502e6d1848937e001aef2c14f8", epstein_exposed: "sha256:e980ca2613c4a9672f7b4ee41b6ef2f0b0210043fe568243d4448ca0156703df"}, key_hash: "sha256:b529483c7064a380e12cf0fa91ce72ad38bf5aacaf55f853deddafc4d4d9bfc1", last_seen: "2026-12-09"}

	"sha256:b56fb43dde585a31d2b3dbb66392838de5bb667b0bdf5a2f707a5302b5a10290": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5d7f8335710e035ead9e190aeaa38a1c99f1199e4ed4e6ffcce63ddf6e5ffce5"}, key_hash: "sha256:b56fb43dde585a31d2b3dbb66392838de5bb667b0bdf5a2f707a5302b5a10290", last_seen: "2026-12-09"}

	"sha256:b596a30f341952e3a41aeb8ea56b7bb28d46943debc8f30549dd0d06882d97e3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1375f3b186c52180000f82aff6863161e017b15168d46be991f8aa49e02c9cd4", epstein_exposed: "sha256:d8b7f797d2ee847c9ed2efa2ec4682a6ed7eeacd7d6b42785de53ee39dafba58"}, key_hash: "sha256:b596a30f341952e3a41aeb8ea56b7bb28d46943debc8f30549dd0d06882d97e3", last_seen: "2026-12-09"}

	"sha256:b5bbb91bdd4187d197a82df676b60b09a728c3046ff05f2d403cde9370959506": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7aac4009d68f5ca76be1d7dc6f48efcfdd80b219becc45331bc83f61daa87fa5", epstein_exposed: "sha256:8c3d1ee92ed71accfb620c73d2a1bdbc497a856920beec96ca7fb7f4c7647c39"}, key_hash: "sha256:b5bbb91bdd4187d197a82df676b60b09a728c3046ff05f2d403cde9370959506", last_seen: "2026-12-09"}

	"sha256:b5dba01849b9098d80bedcb2907d8e1d4d113a2dfc3f75588aa07a2f98400e19": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0b26ea4772728c16c670034937b4b4f59bf508f8ca5f0a262f0b1dd70da32bc4", epstein_exposed: "sha256:fa0ecc97ebb0a4b0d389aad4ae56285738d45c513e0518ffcf622afb8425fb98"}, key_hash: "sha256:b5dba01849b9098d80bedcb2907d8e1d4d113a2dfc3f75588aa07a2f98400e19", last_seen: "2026-12-09"}

	"sha256:b6498edbdd147afd4cd10cd3a643d481c565c49473945b4b2fa80807c6e692e6": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ff11bada3f10b1d655c080fe760bac8f2b587099cfb271075a5c4f0dedc36a15"}, key_hash: "sha256:b6498edbdd147afd4cd10cd3a643d481c565c49473945b4b2fa80807c6e692e6", last_seen: "2026-12-09"}

	"sha256:b6501c682ea426f56802abfc184b4073316b2a725f735de7afc7b64005d2a3fe": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:303b6384f075f4c2e43608e3139e53c0bac005a42431b77ebf8cc7d76cc3c91e", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", duggan_usa: "sha256:264502035d356b9c2655aea5c67dddaef70b62d0e6551b0971f75aaf4eb17b30", epstein_exposed: "sha256:988b6986d13c173f1e868eae79faf6b909986c39a63caa528ba57fa9a66061b8"}, key_hash: "sha256:b6501c682ea426f56802abfc184b4073316b2a725f735de7afc7b64005d2a3fe", last_seen: "2026-12-09"}

	"sha256:b66b9f710a3c9762fc3ce84e8c367bd150dd27946ae7616c97eb39e3451020d9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5"}, key_hash: "sha256:b66b9f710a3c9762fc3ce84e8c367bd150dd27946ae7616c97eb39e3451020d9", last_seen: "2026-12-09"}

	"sha256:b67b83738c2f4353b492ceefab64962e70afebb42567146f724352ed9e6d5a7c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aca6f85dc39f47574a91715f25b13372985e960ac008c821b5c624b2eca87fce", epstein_exposed: "sha256:33316cb16992fec6b94defbed450763c53979a4c2fddb6fe1e5b3210b69f0a7f"}, key_hash: "sha256:b67b83738c2f4353b492ceefab64962e70afebb42567146f724352ed9e6d5a7c", last_seen: "2026-12-09"}

	"sha256:b6bcf71257808013cea6e7910eeef99804e0af3c73dc609e6714b1a5036a6877": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6c26374edb21f3736d157a01f33644048144eb4f7ff307d0594d41d1f0089a49", epstein_exposed: "sha256:8bd266bb8c95aeb0a667745cb8a1eb9f037989a2a9eb21c0713969c14b3a1915"}, key_hash: "sha256:b6bcf71257808013cea6e7910eeef99804e0af3c73dc609e6714b1a5036a6877", last_seen: "2026-12-09"}

	"sha256:b6cbbbc0379786b95472c8702da226c2eb5d0cd302d1c6d2ee97e76913794019": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ac36897c4499d7e8f24ef05aaa6da670c08799e65d743e2e1ca2d7dfe50ec7c7", epstein_exposed: "sha256:4c89df365f956abec26fa7af6196a4060aceee1992a83ee6d955772f507febc0"}, key_hash: "sha256:b6cbbbc0379786b95472c8702da226c2eb5d0cd302d1c6d2ee97e76913794019", last_seen: "2026-12-09"}

	"sha256:b70ebe138e55ee175598b2d5b3f11cffe848b6ffe1f651da57741302310a2eee": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:79ad7c3a0af3e6bc70b6c97b0550a13413b3d6d5a175a0da9da99f3094f849c9"}, key_hash: "sha256:b70ebe138e55ee175598b2d5b3f11cffe848b6ffe1f651da57741302310a2eee", last_seen: "2026-12-09"}

	"sha256:b71e0d45edfb7a8a374208284492d52febc681ccdb658bbfe14f94f12f09dfcc": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:b71e0d45edfb7a8a374208284492d52febc681ccdb658bbfe14f94f12f09dfcc", last_seen: "2026-12-09"}

	"sha256:b74e0e30bade7e80bbb3dbc6fa4e5b4ec6a254c4c811bea80280d13a765fe120": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b43647b95de0a3c2e041d20a575ab8ec0953a2533ee372445c2088cd09b62d6", epstein_exposed: "sha256:2e8bbe57825f53c4b7de7bab456a883616c29d4a1ba04114c332a05563915e86"}, key_hash: "sha256:b74e0e30bade7e80bbb3dbc6fa4e5b4ec6a254c4c811bea80280d13a765fe120", last_seen: "2026-12-09"}

	"sha256:b7648c8faeeb8ceba47778776d0d88da399c8550e0ae40df20b3734f558b223f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7917e56698dc44f2fb8181e616a3a4a171c2bb580ff3e47924f213e4504bf0ed"}, key_hash: "sha256:b7648c8faeeb8ceba47778776d0d88da399c8550e0ae40df20b3734f558b223f", last_seen: "2026-12-09"}

	"sha256:b78b8ca13d2f5ace5e0fe2fb411f349e39f05d7dfd07fc4c9a88c11c10178f53": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e6e5e645942d9cab7a0b2dc23841e18d862ea94905772646e4ef91441f5915b1"}, key_hash: "sha256:b78b8ca13d2f5ace5e0fe2fb411f349e39f05d7dfd07fc4c9a88c11c10178f53", last_seen: "2026-12-09"}

	"sha256:b7af432e9ef3afcf71f97a54e42c5bc7f2c7d0cdb9b6a3dc9aa42c9dc03595d6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:633926a02da1c8639590cdf032e522f880be93808234e455c5c8871a063a8575"}, key_hash: "sha256:b7af432e9ef3afcf71f97a54e42c5bc7f2c7d0cdb9b6a3dc9aa42c9dc03595d6", last_seen: "2026-12-09"}

	"sha256:b7c548b27174a5fef582cfef72298f8478600660f64ddc26a8d92a5b4fe11913": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:b7c548b27174a5fef582cfef72298f8478600660f64ddc26a8d92a5b4fe11913", last_seen: "2026-12-09"}

	"sha256:b7e7f55c5aaa48116e8a5d7f3494b88984d79feeddc72ff0757e6a0b444237a3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0bcc9520d71131f2a287f3494d39c3c657530a145cd56000b4c4c58eabd4eb5b", epstein_exposed: "sha256:91d31c0879492f28caa04a47e97ce50c2ecfcfe8e9c5c0fa6dc50c53b5814cd7"}, key_hash: "sha256:b7e7f55c5aaa48116e8a5d7f3494b88984d79feeddc72ff0757e6a0b444237a3", last_seen: "2026-12-09"}

	"sha256:b84d10088b93cd3de70b0a4bcd34b1779713b93d3d1a8c1515cbb5de01bd4547": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:184a7ff33c42332d7608db32a9197c3bd1226785faa55d8973fe2a43f239bc65", epstein_exposed: "sha256:eb4104916558f7342983b4b47339c8bb0d346102b9a353120ed0c05dc224df4a"}, key_hash: "sha256:b84d10088b93cd3de70b0a4bcd34b1779713b93d3d1a8c1515cbb5de01bd4547", last_seen: "2026-12-09"}

	"sha256:b8803c40e77ab965ba3bd18ec09db50eb055f4a49a43546715ea321000806f91": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2b8ee62fa6c0036049cc1f6a5cc1d934d021f63463732847da691998d31742e5"}, key_hash: "sha256:b8803c40e77ab965ba3bd18ec09db50eb055f4a49a43546715ea321000806f91", last_seen: "2026-12-09"}

	"sha256:b885df5ad1944c308bf87c60a88a909122e9040a45d54dd0b0b09ecf660cc332": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8df40b31a60f891595c5958b7db75d2eda5ab06995673c07ea842955c83e9530", epstein_exposed: "sha256:9d1a7f69b3a8db24cdac3911e68a395b600f1ff8ccfddc8509dc7aeb7fbb4ce4"}, key_hash: "sha256:b885df5ad1944c308bf87c60a88a909122e9040a45d54dd0b0b09ecf660cc332", last_seen: "2026-12-09"}

	"sha256:b898419cf3050e74df26b335bab4f841c87d96f77a7e9f568f43835648afa9a2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fad02538fbcf35116faf5d7758779530f98ee7540a2d443167f3e6145c0c37a7", epstein_exposed: "sha256:5a921b847a7508714c4f4ee7b235361feac63433a995512395d1ff3c9f2b43a1"}, key_hash: "sha256:b898419cf3050e74df26b335bab4f841c87d96f77a7e9f568f43835648afa9a2", last_seen: "2026-12-09"}

	"sha256:b8a2df26b90b1b94589e2dc1b3dcce20428fac91d4d0259bc764fb5ba5ef932a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ef6a11d24e05cf29a67c7a48b2767d9be4a4baca2ac3ca379c502a1b7a129eea", epstein_exposed: "sha256:d23bb2e42aaac929626abf4da452fcfacf5347b029112629a1dac5d53ad718d0"}, key_hash: "sha256:b8a2df26b90b1b94589e2dc1b3dcce20428fac91d4d0259bc764fb5ba5ef932a", last_seen: "2026-12-09"}

	"sha256:b8b7bb7770c988a93bacc119c48d9aa1f06e4be1adbe4cf35b27586025d8621d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:af1daef92ff77c35ef717af4e415c4b69ff6c05f19aecc3f4d38827ff812da83"}, key_hash: "sha256:b8b7bb7770c988a93bacc119c48d9aa1f06e4be1adbe4cf35b27586025d8621d", last_seen: "2026-12-09"}

	"sha256:b956066839ee9ce6860b1e818f76c751dba09cf52f7afbaf6d4fb60a0898c136": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:168272b32f7b7a37f4333ea97439612acf38f34aebcb3225e9b48825298db0b7", epstein_exposed: "sha256:9d3bc1c655189313627a46a3b78cef4d3f234432e83606d31f18cc41d6ddf1d6"}, key_hash: "sha256:b956066839ee9ce6860b1e818f76c751dba09cf52f7afbaf6d4fb60a0898c136", last_seen: "2026-12-09"}

	"sha256:b95b317cf7c5a2b1010af4d8e6ab4303f0d9398508286214a411994e40362624": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:b95b317cf7c5a2b1010af4d8e6ab4303f0d9398508286214a411994e40362624", last_seen: "2026-12-09"}

	"sha256:b97a8d71ad9cf8a141dc1fc60639daa584d45891210daf126c67e6fd00483566": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:daab29f727dba269d06fdb973596f87400976984177ecdcd86e6da1ebfe51514", epstein_exposed: "sha256:ace7af5893c58938757f44eb1beb728ba2fd005e365a68fc6c991350b5c9a5c1"}, key_hash: "sha256:b97a8d71ad9cf8a141dc1fc60639daa584d45891210daf126c67e6fd00483566", last_seen: "2026-12-09"}

	"sha256:b97d57d50d82c67b78fdfd913e6a4eea5177ca54148458aa6028a43f409ec92e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:15bfae9adfcee38c6d7645628e5d028f3a437084a4104886946540774d38671a"}, key_hash: "sha256:b97d57d50d82c67b78fdfd913e6a4eea5177ca54148458aa6028a43f409ec92e", last_seen: "2026-12-09"}

	"sha256:b98768eb67b0cc06c7f1bbc78892eab849c4b539e96f098593ac5173043c3dff": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1bdf52ab4a9a88cef9f0784f3fb6ccebae37ccfbdb3a492f37b09b35bda2abda", epstein_exposed: "sha256:6e22b55674e8a690c265c1367b05cfe3b0decb50b95d48706f7b1a941051707e"}, key_hash: "sha256:b98768eb67b0cc06c7f1bbc78892eab849c4b539e96f098593ac5173043c3dff", last_seen: "2026-12-09"}

	"sha256:b98c2667a74d862ea54eda592468e8e57fe51f6898b3f12f40577b2b96de1ae0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b69e445e4ddc7f39980ed4d4f22064373d0fccc041f2d475ebb73f4ebfa30df", epstein_exposed: "sha256:78e8e5b6dfc919680d4621d25ef6288d9760eb7170505be7842cf2918c79294f"}, key_hash: "sha256:b98c2667a74d862ea54eda592468e8e57fe51f6898b3f12f40577b2b96de1ae0", last_seen: "2026-12-09"}

	"sha256:b9ba7cc899eb38fc69f3bb989a5dfb6e064ae26bcff133e4130977de1e960e7e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e75cd9b2c36bf397f0e48133ff5e5d708aff5ec808e293f69940b60a77e101dd", epstein_exposed: "sha256:6353757224c52509de4d670bcc4421124d9b307d98c79948e1e05b2d83828310"}, key_hash: "sha256:b9ba7cc899eb38fc69f3bb989a5dfb6e064ae26bcff133e4130977de1e960e7e", last_seen: "2026-12-09"}

	"sha256:b9cb53ebb9852288fb14562c58cb2cad03c5f88d38b0cd0e69fa08fae61ad6fc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5b1dc93e1ed77be05211ab5565cfab87489f16d568418adf6a8b0f9063a7abcd"}, key_hash: "sha256:b9cb53ebb9852288fb14562c58cb2cad03c5f88d38b0cd0e69fa08fae61ad6fc", last_seen: "2026-12-09"}

	"sha256:b9f875455c1232133d75675cb8c1af7c945e31a1afc30bde13b5368a42717eed": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8d38a9fd8acf9912f3d57a23159e7d03fbdf21a2bf29cae9f229c47e67d058a8", epstein_exposed: "sha256:3645d44c3136a641704cc7f1d34c1791eb8f63f837712cb665ddcf050ab2bfa6"}, key_hash: "sha256:b9f875455c1232133d75675cb8c1af7c945e31a1afc30bde13b5368a42717eed", last_seen: "2026-12-09"}

	"sha256:ba1ab70e1bad7c15169c96be8e67f02b0049241c7330ab2b4f53ca8024420765": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2f678a8287fb18534375360dbe8bfd5e0e8dfd74b9f10ad53b7b1b6c2af73477", epstein_exposed: "sha256:308dc4b7496f7bc142c7d1d069e7d6101b08e931f3374d5c7d8f2d9c95b64990"}, key_hash: "sha256:ba1ab70e1bad7c15169c96be8e67f02b0049241c7330ab2b4f53ca8024420765", last_seen: "2026-12-09"}

	"sha256:ba7b1af9653e540025c9a2b3e9000fe50969c43bf2dcbb50446de95a0e6a2761": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d0e0476f1e0765ef92980382170e3772e8ab6e7e4140be6b424dd95f5519b8ba", epstein_exposed: "sha256:5f2e86e5ad882398b265780336a8344f402357aa2df2938b07ac964edd16fe1b"}, key_hash: "sha256:ba7b1af9653e540025c9a2b3e9000fe50969c43bf2dcbb50446de95a0e6a2761", last_seen: "2026-12-09"}

	"sha256:baff9643b9b351af2fdfc742987294db22c522e824a923996712058419e6e4e4": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:baff9643b9b351af2fdfc742987294db22c522e824a923996712058419e6e4e4", last_seen: "2026-12-09"}

	"sha256:bb28ba2e04e79f59509404823e10546f53210001cb108243594d8f5b7cfbac5d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b60f65ca9734a461cb6920df38096d5bf5ee7ac5aaaca24a5754fd0eba328ed2", epstein_exposed: "sha256:172f202692e2a7eadd3cf8c6c69980dd1eee52f2e8a4393a8fa67ca9ffec41a7"}, key_hash: "sha256:bb28ba2e04e79f59509404823e10546f53210001cb108243594d8f5b7cfbac5d", last_seen: "2026-12-09"}

	"sha256:bb7bd36699dcebd1b063fefb48ed93f40439d9776c8b48000f6823847ae7247e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:57a47d58ab347f51422359f766bb1feae757d72016fd2a5cf3d808c089104bae", epstein_exposed: "sha256:54ff7699c72e4016f99a3a0437e18b18c8b56d49dc1d02e06442af8cc7ac6bfa"}, key_hash: "sha256:bb7bd36699dcebd1b063fefb48ed93f40439d9776c8b48000f6823847ae7247e", last_seen: "2026-12-09"}

	"sha256:bb9972e294918d1eecf36b7224534106847af9e519353b6e025a33591748c805": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:820fccc8922f76526cd4d06581742f9b6cf1544b8c62bf9873f0ccf890d9cdfa", epstein_exposed: "sha256:11c2c07eef62ac05de786a7b7a17963e930442c92a9e9bcc70d77f939c95a2d8"}, key_hash: "sha256:bb9972e294918d1eecf36b7224534106847af9e519353b6e025a33591748c805", last_seen: "2026-12-09"}

	"sha256:bb9b576e6c3da0754285a6de1b8fb17e76dd417d536f4dc74096d100f50e250b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b479edfd2617706585172e3f3faf7c274a8afab598daf130d07b2a4c5c321d7d"}, key_hash: "sha256:bb9b576e6c3da0754285a6de1b8fb17e76dd417d536f4dc74096d100f50e250b", last_seen: "2026-12-09"}

	"sha256:bbc2db24df1d707a51a893ef76f76b67ea7e98a95626fa9735192ec7396881b9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b43647b95de0a3c2e041d20a575ab8ec0953a2533ee372445c2088cd09b62d6", epstein_exposed: "sha256:cde4da37e2598039be6c6217de7e2eb8a99a42cb98e18c0df82e039f3c66bce9"}, key_hash: "sha256:bbc2db24df1d707a51a893ef76f76b67ea7e98a95626fa9735192ec7396881b9", last_seen: "2026-12-09"}

	"sha256:bbe3a0b92e8222ffd7f82339c53405dd26306c9cb1573488efd3f1e6214dcd12": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8a17e3e1c18aca5f496e5b08854621a96a3ed2f05f0e2f3d94fd9765ddcc09fa", epstein_exposed: "sha256:9c535fc180de17a5d735e78fc582f9e00c2e1f927747304bace754464ad8de31"}, key_hash: "sha256:bbe3a0b92e8222ffd7f82339c53405dd26306c9cb1573488efd3f1e6214dcd12", last_seen: "2026-12-09"}

	"sha256:bbfd33ca7eab394f1c7f8e87c8441fd5ab6df5e8eb4716fb1b03a4cd47288d59": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ced0f18377b371d339f1c7846740e048c2c3cbcfa5df939cf0bc136cd13e3188", "doc:house_oversight": "sha256:a0d1ab345049dadd166e6756890cfeb0b7bff47bc38d88e30abd2cd94cecba31", epstein_exposed: "sha256:816f4b1a4bd17f3fc6f7c19e022e171bccaf0db5d731d0b43515b7c1d81502d6"}, key_hash: "sha256:bbfd33ca7eab394f1c7f8e87c8441fd5ab6df5e8eb4716fb1b03a4cd47288d59", last_seen: "2026-12-09"}

	"sha256:bc146c431c7cc4009816302697f970fa61edfdf89a6b98340bc64d47fa5e154b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:927ec979c38272f54315ac37eb86d60d3308d326c65dad78b4062fb9558e08f6"}, key_hash: "sha256:bc146c431c7cc4009816302697f970fa61edfdf89a6b98340bc64d47fa5e154b", last_seen: "2026-12-09"}

	"sha256:bc14c402df6f095fcc017ca620d380b9e9a7ac665d2eca9500cc3dfa5914c46d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:518310a533ecd293390db84c06184a061ff6e49dd70a4fa6978a41b712d8a45a", epstein_exposed: "sha256:06bdae8d1633ea4d944a762ff6b55c20d21d930c720ccbef9cc2e9da771643bc"}, key_hash: "sha256:bc14c402df6f095fcc017ca620d380b9e9a7ac665d2eca9500cc3dfa5914c46d", last_seen: "2026-12-09"}

	"sha256:bc19e9f13a70e60a03f26e08e2d152e87f8dc5a195d73082e2ac034c9b072be0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:81cf99f9bd873d7669e8bc2ae9954b99a6f831cb986983c94eb264a630a2deb2", epstein_exposed: "sha256:54ae222c64449ab940fc3d8a15f174eacfe66bb6b4a28a0eebf186549cd5e06b"}, key_hash: "sha256:bc19e9f13a70e60a03f26e08e2d152e87f8dc5a195d73082e2ac034c9b072be0", last_seen: "2026-12-09"}

	"sha256:bc25a594833ad81fc55f0077c06320ee1c75b60259ac680b1950b8fc1c3dc917": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:11baeaafb4c03879794d15108e236eec50180fc9763c4d14823511978f481d8a", epstein_exposed: "sha256:96d1106d2238c1ca23940aa3618172ee2163902ea1a95c542450205c26c6e262"}, key_hash: "sha256:bc25a594833ad81fc55f0077c06320ee1c75b60259ac680b1950b8fc1c3dc917", last_seen: "2026-12-09"}

	"sha256:bc3d56dc01da24856837101f1b8b69fa57045b6db671f5ea7e0187bab5891423": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b1f954f790505ab66787b8d2c7179e3dad615e22dd9d396d60e6d60f0e05e5f9", epstein_exposed: "sha256:6de15f56d129bcb31534b572417e3609a3e45e48248efb6c60fe3d0953187a1e"}, key_hash: "sha256:bc3d56dc01da24856837101f1b8b69fa57045b6db671f5ea7e0187bab5891423", last_seen: "2026-12-09"}

	"sha256:bc53950560fd573d6454e317bed8d1e4b52311cfc89551ab3479c2950bd1d891": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9205249bc316977aab3a43f25571a84ea02c2d18597275f8b74ccf24ec707f0f", epstein_exposed: "sha256:3d62f65981aee1008aac79e58ec47dc46120094dc8463cb01c79263dfb5becd9"}, key_hash: "sha256:bc53950560fd573d6454e317bed8d1e4b52311cfc89551ab3479c2950bd1d891", last_seen: "2026-12-09"}

	"sha256:bc90600c4be4fdbe534bf5639468dcd6017eab1127f0bd9984dbcfbbe7baa952": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b824d0db31a480ac8328a28dfd3fa484094c03b9c38f4bc0eec92343b5652154", epstein_exposed: "sha256:b3bbe150cc2a9c318b508eeb795d04b2244577c3cfd02944d9ac30d63c59dae4"}, key_hash: "sha256:bc90600c4be4fdbe534bf5639468dcd6017eab1127f0bd9984dbcfbbe7baa952", last_seen: "2026-12-09"}

	"sha256:bc94393f63489417589625ca7cc777ff7677f2183e02f613b69fbf3c37aad786": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:67d5ad345b5bf6cc71854602f935d3198b366d48739eb6815451035729310335", epstein_exposed: "sha256:bfcc678822f9cc4d1e9c1202eda9df9ae3a1699ad07b7a9c4c2a4f4b98717674"}, key_hash: "sha256:bc94393f63489417589625ca7cc777ff7677f2183e02f613b69fbf3c37aad786", last_seen: "2026-12-09"}

	"sha256:bcb3d6b5a42f3a5abb42ffe785f81683741c15d97a3da032db65dd50f074ae4e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:62728bdc81cec30f737aaaf785b6d9d43e106ece465ff915cdd2511c378e0337", epstein_exposed: "sha256:e9fa7de0a800f2de7830ecbdf37bf9f663fa4907a31fdf0218a7874f01809d50"}, key_hash: "sha256:bcb3d6b5a42f3a5abb42ffe785f81683741c15d97a3da032db65dd50f074ae4e", last_seen: "2026-12-09"}

	"sha256:bcbd66e0e701525eed739a9b3875388cfea127122c557d23da9ad162285a40fc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a3a5940fcbb410d580a871b8cb9af7bd9e57a7ab55eb7d9d60c96df2e5c7ad75", "doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec", epstein_exposed: "sha256:448220fecac35369312cac1f2194eb2d811772caeae8377ab3e62856dc86228a"}, key_hash: "sha256:bcbd66e0e701525eed739a9b3875388cfea127122c557d23da9ad162285a40fc", last_seen: "2026-12-09"}

	"sha256:bccd41b9b9cdc19b1971a12d7b067f4106f77193d48ba3b432c8c94209a30720": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f030c7520925dd273af7cf07a52c15746e6981343e3cda222c1d3d57e028ff42"}, key_hash: "sha256:bccd41b9b9cdc19b1971a12d7b067f4106f77193d48ba3b432c8c94209a30720", last_seen: "2026-12-09"}

	"sha256:bd0b593ebe28689f7ca31e08b25e07173b4892627eab57b4b782b55a15e8b4c5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d4c1c8038573a30d63d58a9f725855e16ce0a77a343ce7fb0e4d62baa863e6c5", epstein_exposed: "sha256:eea6f6a079a0d48c5a41380f7753485dd35e69479930e38e83daa59ef1f6f877"}, key_hash: "sha256:bd0b593ebe28689f7ca31e08b25e07173b4892627eab57b4b782b55a15e8b4c5", last_seen: "2026-12-09"}

	"sha256:bd46d940df7386bef70505f0a7a98657dab9f7a681aa41625b1f2b8f2cc0ccee": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:24470c95b0f425ba986f5695d84d1739603dea028af9c7560fce58e252fac153"}, key_hash: "sha256:bd46d940df7386bef70505f0a7a98657dab9f7a681aa41625b1f2b8f2cc0ccee", last_seen: "2026-12-10"}

	"sha256:bd49b57fb4faa9aac4137b6c8cf3f2c04d14bc17bc1537cac9d3216c9b40de77": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:133e41a1672ed294062237f0f2ffc0340abd7e68e6df6bed5d3391b66221b97e", epstein_exposed: "sha256:3631fb596c0e983e6699e085abf7484c929eeda942cb8b8c8e6ac410c53ae5ef"}, key_hash: "sha256:bd49b57fb4faa9aac4137b6c8cf3f2c04d14bc17bc1537cac9d3216c9b40de77", last_seen: "2026-12-09"}

	"sha256:bd8d8bc5b70110105eb5a88063a08cece40c99d655559ae43f35ba0e68769b19": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8f4b562b63b01d2534e351db119db103777b6bc83301b71b4019804e47a409ba"}, key_hash: "sha256:bd8d8bc5b70110105eb5a88063a08cece40c99d655559ae43f35ba0e68769b19", last_seen: "2026-12-09"}

	"sha256:bdad956e70a103c4d5251dc9a242fe3bf3637c1a1d38ed1cc52451be22ccfc3f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:82555edf7d3232212be552f5c0b23e79b555690e024f65dca4b9af041e07546a", epstein_exposed: "sha256:540ffb03b172d99d5a287d692e9b6baf0cab13397df5a4e0d551ff60841e3edd"}, key_hash: "sha256:bdad956e70a103c4d5251dc9a242fe3bf3637c1a1d38ed1cc52451be22ccfc3f", last_seen: "2026-12-09"}

	"sha256:bdee1a393652614e9271ed2a6421ad9995a228541304bcff5956e7cb15dd1e54": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:1085e9ff7d49a8f7ce7c251ea05cdab8c51613035abe09caddd9571d63dc5bc8"}, key_hash: "sha256:bdee1a393652614e9271ed2a6421ad9995a228541304bcff5956e7cb15dd1e54", last_seen: "2026-12-09"}

	"sha256:bdf1b50670cadd2108c070812aa49541e039dbc5d5e0b066d26cde2fd6cf1519": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:87b7fde0a2f291c36ff4e118b20973ae860bb9bae1e2ed0f6c313a0f1b7ee2b9"}, key_hash: "sha256:bdf1b50670cadd2108c070812aa49541e039dbc5d5e0b066d26cde2fd6cf1519", last_seen: "2026-12-09"}

	"sha256:bea2753a6a71670a97919ce5b0f14f87f496b1791f1e0203ce193f8615e93421": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f8edd043731e67de6aedc73a383c0348f1efb41f28d721c8b747b57bb0cad1c7"}, key_hash: "sha256:bea2753a6a71670a97919ce5b0f14f87f496b1791f1e0203ce193f8615e93421", last_seen: "2026-12-09"}

	"sha256:beb1f33f4a07348d1f9425736d6aa8177fd8d414191f0eb11a8a9ee9e9d65d1c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8500b9294d59208d2c6913a5309c6a558a294b781e8ff3a288f71c235f60c99d", epstein_exposed: "sha256:360b4a1be6cad8885031b3ccc8c204dcaee877247c6f3c6a8af1b952021d225c"}, key_hash: "sha256:beb1f33f4a07348d1f9425736d6aa8177fd8d414191f0eb11a8a9ee9e9d65d1c", last_seen: "2026-12-09"}

	"sha256:bf16d6e387021875eba3f428293e4c50cbc246f636ef9410231bf533affa3eb5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bec3124078b6aef69657abcf2d1bca3542e8825a002bc869c4d7499037bfa49b", epstein_exposed: "sha256:0db19c5ddc3b5d4402ac0d1c896ab637308dc8b6bfac672ccd3b207b0ec73746"}, key_hash: "sha256:bf16d6e387021875eba3f428293e4c50cbc246f636ef9410231bf533affa3eb5", last_seen: "2026-12-09"}

	"sha256:bf188c764d65b201a636ffbfb3daeecda902b7bd7840894f1c74d584908bbbd8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b619aca45a6e50032d8406bc4d20643cb7b64fe864644f1171d5afc0350f87fc", epstein_exposed: "sha256:9164c8e409ea1bed3cbc205c84476c697fe8d0d1ae3786155b26b3ffef05076c"}, key_hash: "sha256:bf188c764d65b201a636ffbfb3daeecda902b7bd7840894f1c74d584908bbbd8", last_seen: "2026-12-09"}

	"sha256:bf79e447193eeff1188ac190e07f6293569bb07f046a1252f557896776d6945b": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:bf79e447193eeff1188ac190e07f6293569bb07f046a1252f557896776d6945b", last_seen: "2026-12-09"}

	"sha256:bf8e7cc6cb6676b2e9c91ee341225604e5ef6af652e2d5db3b20efcfa35dd581": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:006a6ea8152905adf7c24b30b71b62bbe13e3345c2ac86a3d98f51a37b94ff66", epstein_exposed: "sha256:b495ac9d9facc063e58da575f3bc22b5152ef6439bed31bfe1ef7ab5832ac34c"}, key_hash: "sha256:bf8e7cc6cb6676b2e9c91ee341225604e5ef6af652e2d5db3b20efcfa35dd581", last_seen: "2026-12-09"}

	"sha256:bfd293b76496e2ead7f2a3a097d5cecfc457bc254d2a6dc3b21bd5498f782bdd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bed82631c659a77decfc71ebd78bfd309008c0a0e868142017b122ed73999407", epstein_exposed: "sha256:da9acacddff0799b69850396db7af9efab251aa988831adf95932991494da02b"}, key_hash: "sha256:bfd293b76496e2ead7f2a3a097d5cecfc457bc254d2a6dc3b21bd5498f782bdd", last_seen: "2026-12-09"}

	"sha256:bfdf92d21cde912a4edff707b1fb9161864edd59d49abe2c5cd529adcf03fbe1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:82290f1dcdb864d4f4d7f9a26c7cc299b670ef1d0d301f74bef592dd716ee439", epstein_exposed: "sha256:27fef93979119ecc4e6fadfe4c5c4be6ece8a755e699a89d68dc6f7c327efce6"}, key_hash: "sha256:bfdf92d21cde912a4edff707b1fb9161864edd59d49abe2c5cd529adcf03fbe1", last_seen: "2026-12-09"}

	"sha256:bff3f4208973ef8d73e61e982adf7ca8c5b0e957e1a3c624eb373e92b08027c2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bad2bcd170fa0822e13ac6c18a4814953aa7d4447070211e3518e32948a45211", epstein_exposed: "sha256:d86ca4f0c74379c7be12c00a527ae4d87cfb9824a5f27a61c973038d217bbbf8"}, key_hash: "sha256:bff3f4208973ef8d73e61e982adf7ca8c5b0e957e1a3c624eb373e92b08027c2", last_seen: "2026-12-09"}

	"sha256:bff46d82c180e0478302711a5eb34a14ad7ae47622851c3f35eabbc7914fe9ef": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8292f454831bdfcdeec58774369752e45168e1c93577cb13d38158d3563b936c", epstein_exposed: "sha256:017f3157b37a98f2d68df4581d02512817a714b152b50522905fe8b030ba14db"}, key_hash: "sha256:bff46d82c180e0478302711a5eb34a14ad7ae47622851c3f35eabbc7914fe9ef", last_seen: "2026-12-09"}

	"sha256:c00b4dddff08f3cc4144c4c9b16d05ef4e4672cb5f7931fc846766431d17bdc7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:70f035a9e60ecc5a9a4fd95ccdace7650a064a87c6637b43682a4d2aef3b3f35", epstein_exposed: "sha256:0151733daf6ce61e3d21f9737df732ed629decd5dbc97e0ca3d2da45d639ee51"}, key_hash: "sha256:c00b4dddff08f3cc4144c4c9b16d05ef4e4672cb5f7931fc846766431d17bdc7", last_seen: "2026-12-09"}

	"sha256:c02ab5cf1c5c3b1c471b400d58982c07990cf9ef5d1896972d8e03522dcc4a7c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7aac4009d68f5ca76be1d7dc6f48efcfdd80b219becc45331bc83f61daa87fa5", epstein_exposed: "sha256:196e59e32a80d0ecfecb72b25ceec0223f529659c0b2b830a4348db074d44f48"}, key_hash: "sha256:c02ab5cf1c5c3b1c471b400d58982c07990cf9ef5d1896972d8e03522dcc4a7c", last_seen: "2026-12-09"}

	"sha256:c042040138bacc83db33fbbd8aea88a4e16dcd97e30bb4c1820710df317dab9f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:15c047046cdce3e079a2026589e46737dee90cd1cbb2710d6e10d92c9bc81923"}, key_hash: "sha256:c042040138bacc83db33fbbd8aea88a4e16dcd97e30bb4c1820710df317dab9f", last_seen: "2026-12-09"}

	"sha256:c060d52f7e246699ac25c1abad3a89aad7b5c418cfac88e4f3ff6da6e62bd3c0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:547b50b6260f99806cd077e4d29119caeb88ead52ab24df0d22b80013e542ba9", epstein_exposed: "sha256:2a8676fb8d38d6392e789e257d0ad19624c0a42cd57d05b1ab5273d3a48fc2c6"}, key_hash: "sha256:c060d52f7e246699ac25c1abad3a89aad7b5c418cfac88e4f3ff6da6e62bd3c0", last_seen: "2026-12-09"}

	"sha256:c06fef52770cd931fc7dd71d85501414d875f49995ffd6d314b6d5eec4b0be58": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59f801f669c371eff0298e79e1735af4323dc369c9f4a643e7e4852ba8d139c5", epstein_exposed: "sha256:3b710c602fa9c6d2a6d6922e28ad6c4554bb549d57e0682c4250c9b638383b5e"}, key_hash: "sha256:c06fef52770cd931fc7dd71d85501414d875f49995ffd6d314b6d5eec4b0be58", last_seen: "2026-12-09"}

	"sha256:c0aae8c4d97b93cb2f864d1573e1a6aa7ab3f52f41454e8fb1c3d7060be6873f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1ea639d39c011f6c784191a8cb5f252bc099da480496beb4a7fae6f23ec5af17", epstein_exposed: "sha256:acdbef6224375a905b187df5100add4f557c9ca4d3f29458de2b7241d0ad9dde"}, key_hash: "sha256:c0aae8c4d97b93cb2f864d1573e1a6aa7ab3f52f41454e8fb1c3d7060be6873f", last_seen: "2026-12-09"}

	"sha256:c0b406722a915d3e99da252037681730202e842e2cc92eb92915322eb3d4201c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:23c9a0528acf66c169e6a2b3323c2830e3e2621ccd53624259de1e6f4a899a3f", epstein_exposed: "sha256:f3be94cc7774761e0992a40ce7323d18ff8b8899e54ad8bad28954631f55d414"}, key_hash: "sha256:c0b406722a915d3e99da252037681730202e842e2cc92eb92915322eb3d4201c", last_seen: "2026-12-09"}

	"sha256:c0c4d6fcf9c3901c3a92ef68aea696fd381a1f9efe67ab322ee88fcb077793e1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0610a9a84ca4ed93e1749b36291f5eeae81e42cb4a8599099d8179a93612e40d", epstein_exposed: "sha256:5dff811db8da8518a9b80dbc0cacffe6ce2ff1f37fda8ad2e52530c3ecba23c6"}, key_hash: "sha256:c0c4d6fcf9c3901c3a92ef68aea696fd381a1f9efe67ab322ee88fcb077793e1", last_seen: "2026-12-09"}

	"sha256:c0d167d02e352799a1d4b31ad7fdca31872b5d021bb396e7f315046e867ba107": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2554ceafdb1fcc99f58848d24a92a90c6938db673f7e38d37b1a0dc486b0b8fb", epstein_exposed: "sha256:4aff225c1b3e67eb8db32ebc45d8d8f80ae620381c20850ed267e588af7aedc8"}, key_hash: "sha256:c0d167d02e352799a1d4b31ad7fdca31872b5d021bb396e7f315046e867ba107", last_seen: "2026-12-09"}

	"sha256:c0f917847b9fb5295cc42c09359362ea7f1566ccfdc06d34880f769ef59f76fc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:79fb6102db7a94fa060bf6417d0df6d7cbef62f6780538dcd847b7637b1b9ea1", epstein_exposed: "sha256:795ea71d2ad18e82cb913ac1281392c2809d52b57ff05c6ee7b6f703e7ed7b42"}, key_hash: "sha256:c0f917847b9fb5295cc42c09359362ea7f1566ccfdc06d34880f769ef59f76fc", last_seen: "2026-12-09"}

	"sha256:c0f974d583b0b5a9e7005c30194c61f08696e4b701865a948a2c05a8dd70e73d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a5c73b14fae62cb7402cf163ca0acd6ac5617743f99e51b64565536b9199a7b3", epstein_exposed: "sha256:c2905137375b0c1c2469e97309e5775eda047b646d3f7f23a7b0087cb85a858f"}, key_hash: "sha256:c0f974d583b0b5a9e7005c30194c61f08696e4b701865a948a2c05a8dd70e73d", last_seen: "2026-12-09"}

	"sha256:c10eca0df5a86cb0f34d5f487028c5694d88d89b7bfe179488339c56bd67ee6b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:92b80165b1b23aface68d5d99ef4f9c4b4b52c26c1602942dd813eed99be973b", epstein_exposed: "sha256:0b97859ea5b548e55ab9fbb9db14f30f2529da860b73bd5fe5a8257cf04e9457"}, key_hash: "sha256:c10eca0df5a86cb0f34d5f487028c5694d88d89b7bfe179488339c56bd67ee6b", last_seen: "2026-12-09"}

	"sha256:c141eb0683613994d2150276eea9af06b0064a532f04fa2f44c174886759112e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:be981e6c2ea681dbdfbc0284ab335f93084582a40ca2f23b2f3de29d1c40f789", epstein_exposed: "sha256:9ce4c3f89d791c1d6bd1480f333067b73d1bc6d83d0ea5b33ebe270dab0fefce"}, key_hash: "sha256:c141eb0683613994d2150276eea9af06b0064a532f04fa2f44c174886759112e", last_seen: "2026-12-09"}

	"sha256:c14a8826242a2f5955bdf2c6a1c501b8abb164f949c1d7f74ac64b74a933cff3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5cbb743f24b67946af9702f6a89d11bd3508e89624b3d6c8277772b731022bc8"}, key_hash: "sha256:c14a8826242a2f5955bdf2c6a1c501b8abb164f949c1d7f74ac64b74a933cff3", last_seen: "2026-12-09"}

	"sha256:c1536b832939d991c0bda07f9e8a7cbb30c9d72499426189e4ea6d8a4369c5e6": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:a8bcb5eb66decba112f8d5440797bd9159bf1d2462c61e0bb30fcaf9b94e9d98"}, key_hash: "sha256:c1536b832939d991c0bda07f9e8a7cbb30c9d72499426189e4ea6d8a4369c5e6", last_seen: "2026-12-09"}

	"sha256:c18f37c085786fbd739f859f493d9add2d2880e9efc3c8820e20375c154996ae": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:725d11c6b77003be7e38124432303ce08c1118063760b42b2b7df4f3c93efaf0", epstein_exposed: "sha256:44b4fda3edc86cec37214fa60a7dde88993c74c3ea428ad2337086bd7ae36d1c"}, key_hash: "sha256:c18f37c085786fbd739f859f493d9add2d2880e9efc3c8820e20375c154996ae", last_seen: "2026-12-09"}

	"sha256:c1b43fe76dd6be47eaf5dc320365ed2cfbb0c1973ae7345bb0c54ca6af08f7e1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:775542c4336914ff1f17fd207c490d0fbd09ac2b81da9317e6d068097a591a4d", "doc:house_oversight": "sha256:14dbf162be46c8644538c5daa455c0268fc0651b96ada0dcf262477571d9b00f", epstein_exposed: "sha256:7f88945919afbcbe832e05e71dc26e21b81362b4c3c4702a74ed2494ffa72fc2"}, key_hash: "sha256:c1b43fe76dd6be47eaf5dc320365ed2cfbb0c1973ae7345bb0c54ca6af08f7e1", last_seen: "2026-12-09"}

	"sha256:c211446c09ef0db1db99c461c2b1679e1c6928a443ea6371ff24ce876683bfb7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d5181b59ec7f28db5733688c053de1d8f1eecb80097241fbd1eb8cccdb685020", epstein_exposed: "sha256:8cfe1fe5f9ca1edfed31f261622cc606ef632506345c1ee5d96e69b403ea1837"}, key_hash: "sha256:c211446c09ef0db1db99c461c2b1679e1c6928a443ea6371ff24ce876683bfb7", last_seen: "2026-12-09"}

	"sha256:c22a93fde28763de6be8be59c4c4cd888346b4b7894930b5872af8475dc8c570": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:60ecb07618e0763d3fb8b185aad59a864c9070ae8e37ebc8a960979c05d4805e"}, key_hash: "sha256:c22a93fde28763de6be8be59c4c4cd888346b4b7894930b5872af8475dc8c570", last_seen: "2026-12-09"}

	"sha256:c22c21f54ccff510ea587cde8381dc231d2d9aaf488b8db53020c308b3aa2fd3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:704af40319e7ccd33dfc6d4fe575012a840e7fc432e93814c2119b92ca38df6e"}, key_hash: "sha256:c22c21f54ccff510ea587cde8381dc231d2d9aaf488b8db53020c308b3aa2fd3", last_seen: "2026-12-09"}

	"sha256:c22e7bbc148d189bfd4399fd135d64c0024e0b97e31702079c6876077d2ab808": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ff175a77229e8bfc2cf117d15f486bbf586b0792ca841d301cad14b3cee6d8d1", epstein_exposed: "sha256:582fd2a7d20719774d0f981527e6df9c01554bb69c5b8812c2fdc959b533202b"}, key_hash: "sha256:c22e7bbc148d189bfd4399fd135d64c0024e0b97e31702079c6876077d2ab808", last_seen: "2026-12-09"}

	"sha256:c27a6968af9536a571afbe5e870f4ebe129a74124725db4291daf2f6332364cb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1ffb7a74a89b9c8d9ad194ef6142a140a8d01f134a15add66e8173649c0de41c", epstein_exposed: "sha256:c1ca4d44267ddf29e3946fa1e7ae4ef920901c22b3a9e2448acfbbfd509e4527"}, key_hash: "sha256:c27a6968af9536a571afbe5e870f4ebe129a74124725db4291daf2f6332364cb", last_seen: "2026-12-09"}

	"sha256:c2afd809f7b79c69b90c193c8c712b9e2f7d332387d094373670ad8fc39ad42c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:61aa297c8fa991aa659df7bb7989a29f04f935d3b4a6fbef1872dfa497113968", epstein_exposed: "sha256:7bb2625f909393ce7af8a3e7d451e423563f5d4ae0b373ca4a5b8b8cef7b536a"}, key_hash: "sha256:c2afd809f7b79c69b90c193c8c712b9e2f7d332387d094373670ad8fc39ad42c", last_seen: "2026-12-09"}

	"sha256:c2b3d1fc31eda835ad121b17c8304581a1fe5a841fd629b497c26edad3476290": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a76e6799885ae1d8513898f31a8677bdd25318f4366f5bebb56c35603fcd2b18", epstein_exposed: "sha256:1d001220eac3ed8583c096e5c9baa11feca05db4d40bc3489d43f0663a296993"}, key_hash: "sha256:c2b3d1fc31eda835ad121b17c8304581a1fe5a841fd629b497c26edad3476290", last_seen: "2026-12-09"}

	"sha256:c2be4f8896ced0b91ba4fdae8ed0e53a06f877685a0ad947a5bfde73e46eacaf": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4aae3aac24f67d75127884bf2d25e1f6eb7630a3e62f78a3105e1be0983d2c45"}, key_hash: "sha256:c2be4f8896ced0b91ba4fdae8ed0e53a06f877685a0ad947a5bfde73e46eacaf", last_seen: "2026-12-09"}

	"sha256:c2c6919cc35e910ffc1db3b083eda10e050510f06716d7ca1ef2a2ec3e64ee80": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:9a35f9279f468338d8e9b77e41b55278242d06218f27ca6993c7161179e9d925"}, key_hash: "sha256:c2c6919cc35e910ffc1db3b083eda10e050510f06716d7ca1ef2a2ec3e64ee80", last_seen: "2026-12-09"}

	"sha256:c304d919dbecc52aa2daf91345ce554b4ca6411aead8249c445f12c7316519f5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:36aa66db4fc4b33ba6a9470dcf0d459e3ec97ce8e850586ec53c3b45b3f82a5b", epstein_exposed: "sha256:cd9a2586aaef15cb4f73df2533d0da79538e85d44de24dd3b3caf0c0718b98e5"}, key_hash: "sha256:c304d919dbecc52aa2daf91345ce554b4ca6411aead8249c445f12c7316519f5", last_seen: "2026-12-09"}

	"sha256:c30bfa660f9b32d6f01be76b4bfa204ed5d375b7feaa58ae25036525612a3531": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:54fde68f2f06c3ffdea153559f3be471c9d05ef8ffd88c879fa241b3ca0d0dcc", epstein_exposed: "sha256:eb4e3b583f1cdc01b66289bbdf51a10fff10635ba1f97a8e3b182be58f89a790"}, key_hash: "sha256:c30bfa660f9b32d6f01be76b4bfa204ed5d375b7feaa58ae25036525612a3531", last_seen: "2026-12-09"}

	"sha256:c3252211fb57248a725cbfee41921480bbda985f9e4b24ba97a439da6124d281": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:0683ab9d68e8f7babedae6804e6cf5ccd92821f1acf2f448cf5c3fae3f11a12c"}, key_hash: "sha256:c3252211fb57248a725cbfee41921480bbda985f9e4b24ba97a439da6124d281", last_seen: "2026-12-09"}

	"sha256:c34afee605e4af3ba44d22813f6c7f7fd8317b19913ff8201686b78a4386183e": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:c34afee605e4af3ba44d22813f6c7f7fd8317b19913ff8201686b78a4386183e", last_seen: "2026-12-10"}

	"sha256:c36bd7b76a384cd108d415ed485f37933ddb1ed46b1badb172a79c4590e25d4c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8f8bcbe49e8c5e69293800ba02dca45e1438989ba256a4d060410f5c0136c82c", epstein_exposed: "sha256:2dca67bf296ee33b50f402c7a1a164087e3ea7e9b41414b7571a0635826cc493"}, key_hash: "sha256:c36bd7b76a384cd108d415ed485f37933ddb1ed46b1badb172a79c4590e25d4c", last_seen: "2026-12-09"}

	"sha256:c3a29984370739459929fc84f279978308191ed15d0b6e3fa842a68c7c318bad": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fbaba6de6b9e70dc433152a32450c4836487c1e2a6643b1bc8ffbebdb91c986e"}, key_hash: "sha256:c3a29984370739459929fc84f279978308191ed15d0b6e3fa842a68c7c318bad", last_seen: "2026-12-09"}

	"sha256:c3a6ee127fa23f8b15247f7e81d9e1762f48464602429798f053eac8a86874ac": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4d0a2ce2df90c0a65ed263b9217aedd5ae7588c59557e82d1a4d1c127f9675cc", epstein_exposed: "sha256:45a49e796371105162940f6f7a8792647fe2ef2c99afd848306d56d3fb4c3c73"}, key_hash: "sha256:c3a6ee127fa23f8b15247f7e81d9e1762f48464602429798f053eac8a86874ac", last_seen: "2026-12-09"}

	"sha256:c3d3b9038d8c98c545ced6106236107ea60369330b72f2b905c51e9a8cb130c8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:38d222acf80a4f347d31a00c3225551bfd696d55e04dabba920e60b95e47bdff", epstein_exposed: "sha256:2aa9a5fc7141406f5cb01ca55720e86e7a0aab619f51968f7f1f96f7819b8fe8"}, key_hash: "sha256:c3d3b9038d8c98c545ced6106236107ea60369330b72f2b905c51e9a8cb130c8", last_seen: "2026-12-09"}

	"sha256:c411caa3ffa4f1e415707add1ec65a5d9a8e42b5e2f4ad32834409c3f717a822": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2b111a9d374f02c108f276072cbee5309c08ba69bf2e0d26518df94a718edc4b", epstein_exposed: "sha256:a803122074ab902e420829698e62d04ab5ea8263f8eab34193062154f9daf124"}, key_hash: "sha256:c411caa3ffa4f1e415707add1ec65a5d9a8e42b5e2f4ad32834409c3f717a822", last_seen: "2026-12-09"}

	"sha256:c425bc9b5aa599e0ddc47010e3f206d437cecb6f56e1b0a4728c3498cd4411ee": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aca6f85dc39f47574a91715f25b13372985e960ac008c821b5c624b2eca87fce", epstein_exposed: "sha256:01f1a7df5557914e33861195243c07bff05887d7666227c02ad18c525aa89d8a"}, key_hash: "sha256:c425bc9b5aa599e0ddc47010e3f206d437cecb6f56e1b0a4728c3498cd4411ee", last_seen: "2026-12-09"}

	"sha256:c43dda29f981223637604f2a21b265e4f9062a5b4026ada6cc91b8845f1866d4": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:bf94bf5a3a86ecd8b6e96aac0d83326578e7fae2f5494d578db90487504b79ad"}, key_hash: "sha256:c43dda29f981223637604f2a21b265e4f9062a5b4026ada6cc91b8845f1866d4", last_seen: "2026-12-09"}

	"sha256:c44f4bdc7abeb7494434a0ecadb8df031d56447441e67ac8411b5da8bccd5514": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ef6a11d24e05cf29a67c7a48b2767d9be4a4baca2ac3ca379c502a1b7a129eea", "doc:house_oversight": "sha256:a0d1ab345049dadd166e6756890cfeb0b7bff47bc38d88e30abd2cd94cecba31", epstein_exposed: "sha256:99eab7c06cc04fd5fb4e90b7743825044805825ac09435201d061d4d8a5fdc06"}, key_hash: "sha256:c44f4bdc7abeb7494434a0ecadb8df031d56447441e67ac8411b5da8bccd5514", last_seen: "2026-12-09"}

	"sha256:c4a38b8c2080e6c3dfaceecfc4e4ad7436333e9ca72c55c7080597eb4e6e1f57": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5d473c8cbb25823b5fe9d94c4e94ecf254f2f33770b88bee3e7cb16e40cf97a8", epstein_exposed: "sha256:cb6e11bcaaa6ff3522130216d6c29d7889255cb926c2d05af2441a23db374e04"}, key_hash: "sha256:c4a38b8c2080e6c3dfaceecfc4e4ad7436333e9ca72c55c7080597eb4e6e1f57", last_seen: "2026-12-09"}

	"sha256:c4ae5f4048b96facf42f2fe05c73469dc04b0f78f11244e0dc312698b84c5884": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:c4ae5f4048b96facf42f2fe05c73469dc04b0f78f11244e0dc312698b84c5884", last_seen: "2026-12-10"}

	"sha256:c4bbdc154203b4a44ea41d130f3c12f2df43d5b7180cd6e33a0ff2fd8f43e7d6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dfbc54cf45b73d5cc6235a648ce9f79d454cbabf7ce1ec8ec29a694596410d0d", epstein_exposed: "sha256:7df8cd36e030fedb8c33f923392f9dee152d505b5021dc6b6279f0c225abd86b"}, key_hash: "sha256:c4bbdc154203b4a44ea41d130f3c12f2df43d5b7180cd6e33a0ff2fd8f43e7d6", last_seen: "2026-12-09"}

	"sha256:c4f493e9d654da9add729487e68108e85796cf437dde6bcd97b874cd021255f0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:719b491d7af70864af700aaa7e107cc810d4ce74612bf813662b737d5da55f8d", epstein_exposed: "sha256:c1d1a46a2ef0747a92f319ac4ef9d2a741fdcb806f9e5f5d01fa8fc8f70ee1b6"}, key_hash: "sha256:c4f493e9d654da9add729487e68108e85796cf437dde6bcd97b874cd021255f0", last_seen: "2026-12-09"}

	"sha256:c4f9ce6dd237f89fe1e332b43268508fc40aaf0310bfd33ebadaae6dc37b998f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b43647b95de0a3c2e041d20a575ab8ec0953a2533ee372445c2088cd09b62d6", epstein_exposed: "sha256:f79c9e94a0aeaa3836bc9a259be4b014b6d9f0296c032ec55854ec0dabab0b59"}, key_hash: "sha256:c4f9ce6dd237f89fe1e332b43268508fc40aaf0310bfd33ebadaae6dc37b998f", last_seen: "2026-12-09"}

	"sha256:c50e2046cdeed868902de3a98cf821a0803dfbc369d0e71efda87bced3f32f04": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:6b3c906b4a7fc0967a141097ff97e94f25baacb924603c7d0e0014b4d635d336"}, key_hash: "sha256:c50e2046cdeed868902de3a98cf821a0803dfbc369d0e71efda87bced3f32f04", last_seen: "2026-12-09"}

	"sha256:c578836a4c0b7d9c941764701b030c17eaecf26bc13123e8593a01e4ade145fe": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dd6a8b5bcadedee75d09248a024b0d5c817f51e52f6ffa61b0866bc67c1b103d", epstein_exposed: "sha256:51ea2d10520bc536c9bbeee5681ee444b26487885f0e93832eccb4b0168a2cd9"}, key_hash: "sha256:c578836a4c0b7d9c941764701b030c17eaecf26bc13123e8593a01e4ade145fe", last_seen: "2026-12-09"}

	"sha256:c57f61af517a1f9c812e1526d7db7dc73c0cdc0abfe357cb8fd274927e6544f5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:26ded3e2f41271dfc6aa3e39023ca383d37be03b7b94edcaaf6375dde4638c96", epstein_exposed: "sha256:a7e20854ae106db50306975ccdfc43c5b81e4fd340534ea8c0db5099eb32244c"}, key_hash: "sha256:c57f61af517a1f9c812e1526d7db7dc73c0cdc0abfe357cb8fd274927e6544f5", last_seen: "2026-12-09"}

	"sha256:c58d573942e4fc62b5448d04a08cb1586a3da76bf8e19cc43673662f628eb715": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:229fa772d35a79d55c0fb35463dda731bc7e18a73197de25282055d1923c5f27", epstein_exposed: "sha256:21f73588734a2cd8a0c4e2906499a3024506895572f965e84f6408a53c03a5d2"}, key_hash: "sha256:c58d573942e4fc62b5448d04a08cb1586a3da76bf8e19cc43673662f628eb715", last_seen: "2026-12-09"}

	"sha256:c5cf89492d2ed8ce01c811c90aab515f8a75278f8a68eba37e5d367678501b24": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8a50a44bf3819640c8c2771cf9d227ac20424626c74becfb3ffcb6da711d9c7e", epstein_exposed: "sha256:feb76429a612b15969e96e7488eea4f29aeafee4f5a3ae97eb22d321d6fa8f0b"}, key_hash: "sha256:c5cf89492d2ed8ce01c811c90aab515f8a75278f8a68eba37e5d367678501b24", last_seen: "2026-12-09"}

	"sha256:c5d216caa02a4c2cc43b997b7ebb7e16e3ec7c4c8219a47af3f1e3c36d3de3e1": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:563ae27a0a9f8ca122b9ad799e449c275db6356c3fba99d4ee31683cfe2406bc"}, key_hash: "sha256:c5d216caa02a4c2cc43b997b7ebb7e16e3ec7c4c8219a47af3f1e3c36d3de3e1", last_seen: "2026-12-09"}

	"sha256:c5d72b8e99f3807bc7f916c573bf1accd693cfcb115f0b30e5f6321427304634": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f3591e807b74233d723ec1913c30fe8a5883330d3594bf0c1c98e49261004aed", epstein_exposed: "sha256:fa8fc6d8fbe989087dcf7d304b126249fe3b4d77cf08a823e2df2b1778fc163f"}, key_hash: "sha256:c5d72b8e99f3807bc7f916c573bf1accd693cfcb115f0b30e5f6321427304634", last_seen: "2026-12-09"}

	"sha256:c636fe44faab23107baf04e813ebceda155a58452fd816ad2a9cb31b90df9614": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e96d08791a10857b3472be9047407c736e119844847dd8f77d3cb05e812f22c7", epstein_exposed: "sha256:8313f382f9e561096ea1b818c059b652b487f3597a069333a285d5247071523a"}, key_hash: "sha256:c636fe44faab23107baf04e813ebceda155a58452fd816ad2a9cb31b90df9614", last_seen: "2026-12-09"}

	"sha256:c65264b441fd8ab11ad42d51c74b3b1a68db98465c6582920f1c91fa17252c41": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e56580d78f66c1d1cea1e6e98414142929bacf0394286919eb9b650460e18971", epstein_exposed: "sha256:9f47346b1eea380b9aae53e23aa95b9ddfea373001b34d4bdbd4000cc1082b8a"}, key_hash: "sha256:c65264b441fd8ab11ad42d51c74b3b1a68db98465c6582920f1c91fa17252c41", last_seen: "2026-12-09"}

	"sha256:c6d07522d26ece3bc79f0601bba4274ffb90d91ffc5b296900aee2bf26bfe636": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:28410676931a7230d5eff32f194a572d985be91c2636b9843485ef8f338e4f9e", "doc:house_oversight": "sha256:baccfb8231644a3889e60cf74f4b232c29934db81aa84fdaea812f6cc4dc84a8"}, key_hash: "sha256:c6d07522d26ece3bc79f0601bba4274ffb90d91ffc5b296900aee2bf26bfe636", last_seen: "2026-12-09"}

	"sha256:c6e2bf0330c25695cf1d788c5c238e9b2c2e011bcfd21e29f6f36b15501c4729": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:dfd13c74e76911c6a16c30395a80dec979834a678a4461fe12d947ed59d67809"}, key_hash: "sha256:c6e2bf0330c25695cf1d788c5c238e9b2c2e011bcfd21e29f6f36b15501c4729", last_seen: "2026-12-09"}

	"sha256:c72e68e39770e3af6b9bfea44aee3fdf055b645da20a9a74ff6a3c08fecb3976": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:c72e68e39770e3af6b9bfea44aee3fdf055b645da20a9a74ff6a3c08fecb3976", last_seen: "2026-12-09"}

	"sha256:c797f207bb9f091ea4ed4830d67e2ad3fb70e94bc2670c2b4aa7f31f9acaeb0f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1c865c691378e299d53a5fcf0d3941b6371ecfb9ae4eb6195917939b500f3e07"}, key_hash: "sha256:c797f207bb9f091ea4ed4830d67e2ad3fb70e94bc2670c2b4aa7f31f9acaeb0f", last_seen: "2026-12-09"}

	"sha256:c838382ed089970ee1228d9f709296b0989c6ee0ad67c64cb905d613a3bbc468": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:46f2c1ad1c899bb0b6b02fd6d5c5119b639b6e05ec727ccd081be67506732d16"}, key_hash: "sha256:c838382ed089970ee1228d9f709296b0989c6ee0ad67c64cb905d613a3bbc468", last_seen: "2026-12-09"}

	"sha256:c85d36555832cfb40473af0e2f73cbead5fa1e14bec5bc31647d9b6e4b962ce0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8287f23443cff75a5b03b3c3ef004f5a5a988f8fedf96244e9c2146f89d26e94", epstein_exposed: "sha256:ffe44d0f034676f10495e5db05bcd71a9f2cc112440997bfe9f5e155f0c051f3"}, key_hash: "sha256:c85d36555832cfb40473af0e2f73cbead5fa1e14bec5bc31647d9b6e4b962ce0", last_seen: "2026-12-09"}

	"sha256:c88fe01b4c731d4f9eb17440afd8118515347c28384160ac8fc0279841de9ed6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:16af93cfc1c992ce633912ff83f2b0e061f36eee1bba688329aa899cce5dcb41", epstein_exposed: "sha256:c1608c2125bb2396dedbba227b73cdb2f9e2eff9ed29100032e0b1537a1c900a"}, key_hash: "sha256:c88fe01b4c731d4f9eb17440afd8118515347c28384160ac8fc0279841de9ed6", last_seen: "2026-12-09"}

	"sha256:c8b15d5be99cc5c4554981b04ffaafc031d7fb6c32910c8112dcc2cd0bafdf84": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:6d028c530a350596778307821b1488ad77e95be76cdfc2f08b646e4ca82b08ec"}, key_hash: "sha256:c8b15d5be99cc5c4554981b04ffaafc031d7fb6c32910c8112dcc2cd0bafdf84", last_seen: "2026-12-09"}

	"sha256:c8be5f08811ea3c78b868ca2609b69bdadd7607926d8412396551c83fd69cb28": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:bdd85091ad14aed021e90593954e0e422537edf1fcbfb1ad0d0364e90b817b5e"}, key_hash: "sha256:c8be5f08811ea3c78b868ca2609b69bdadd7607926d8412396551c83fd69cb28", last_seen: "2026-12-10"}

	"sha256:c8d55f7794660af366da2b12ec6348713e3e563190db66842f9097e4e3ec8c6b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c9d45f84130804dc531f397396f98308e36e03533c23d6cf41a0f3025a38b7bf", epstein_exposed: "sha256:f47dbe016643dd0b3b2cae2e89040fb401da05b2c4543b0eb100131690421749"}, key_hash: "sha256:c8d55f7794660af366da2b12ec6348713e3e563190db66842f9097e4e3ec8c6b", last_seen: "2026-12-09"}

	"sha256:c8dd7782d683a78f7d624f1b309da6acd91ab26aee6dc541a065094e11be310e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:61b38c6901883725c06c202679c27a86e3f63b5440ad4b09cd22ef80c50826dd", epstein_exposed: "sha256:30f821703128e9bb2b435410e8f25d904039e83c4fbe64377350be5f6d6da6fb"}, key_hash: "sha256:c8dd7782d683a78f7d624f1b309da6acd91ab26aee6dc541a065094e11be310e", last_seen: "2026-12-09"}

	"sha256:c8e2d2a59b3d7e996b33551c35cd3d68ebd5c8522aeb0e8cd0b535111b61d4cb": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:c8e2d2a59b3d7e996b33551c35cd3d68ebd5c8522aeb0e8cd0b535111b61d4cb", last_seen: "2026-12-10"}

	"sha256:c8fdcf96522cb0719d83f28f3369f34075050f1dcafe0cbbc933f37f1d6b8f41": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b69f6afde4685a4efc8c86e9027849d00d1d1a6a9f10e547a4e748d7f4d03424", epstein_exposed: "sha256:c44ad94e3f1145d8587e8e61a9fef72b02e1abb90fc1f6119b9a2721fa6a2f2f"}, key_hash: "sha256:c8fdcf96522cb0719d83f28f3369f34075050f1dcafe0cbbc933f37f1d6b8f41", last_seen: "2026-12-09"}

	"sha256:c918959728a96ca15608599f6997d19aed8d70e683978a6ba1c648afce4a5d96": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0ed0d5eba69a4ace859caba69f606381efd5084bee2b4669672aa4f371995014", epstein_exposed: "sha256:416d087c86a2c6a14674241306dfe8c939c5a60a45938202bd9f069ddad93775"}, key_hash: "sha256:c918959728a96ca15608599f6997d19aed8d70e683978a6ba1c648afce4a5d96", last_seen: "2026-12-09"}

	"sha256:c91c3dd5044a339ba9ac32f3d3bc93ac05c9224318da74f9a9489ac9f5c83a26": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:c91c3dd5044a339ba9ac32f3d3bc93ac05c9224318da74f9a9489ac9f5c83a26", last_seen: "2026-12-10"}

	"sha256:c979072097f18acb97bd20c9fe28fd5f9121c6717ec8824e9dd65b712deef0d2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:33f258a8dbec3eaed46c7fa4d9d83d9418dcfa2f6397e40be2d910a7225ab257", epstein_exposed: "sha256:b5ba2d64acb2c38699713cfda2c3a586239ccb0f89bfcf8f93b9becf70c465f8"}, key_hash: "sha256:c979072097f18acb97bd20c9fe28fd5f9121c6717ec8824e9dd65b712deef0d2", last_seen: "2026-12-09"}

	"sha256:c98fa149b7e8a1a884df4eaf4ecd0e4ddd46f980e25de6277fbbc161c9d4cc42": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8167677f24a59aad71866694a9bfdb343e5ff073714590e772930d1b6cec4720", epstein_exposed: "sha256:9922fe865c713f7bfd00da4cf88fb98a831fe74c263e5a4f422a9004df593c47"}, key_hash: "sha256:c98fa149b7e8a1a884df4eaf4ecd0e4ddd46f980e25de6277fbbc161c9d4cc42", last_seen: "2026-12-09"}

	"sha256:c9ac8238bcc3d76666de763eea47286514c2393c74b15be65d178872940bd39b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:6b2a5aa11dbfc2329a53e3ae16b9483e9d32e5e3b7d90552d815fc776fce81e7"}, key_hash: "sha256:c9ac8238bcc3d76666de763eea47286514c2393c74b15be65d178872940bd39b", last_seen: "2026-12-09"}

	"sha256:ca34248c6fee44387a4730d1d4f7981bcb07e09de409350f9c97a40dc1facb66": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:02711eb8bb1689c11f7a555670a24fa2a5d1e9b23e10d2cd90d7bc938cb35002"}, key_hash: "sha256:ca34248c6fee44387a4730d1d4f7981bcb07e09de409350f9c97a40dc1facb66", last_seen: "2026-12-09"}

	"sha256:ca6f6d1b341ca6187931e5c99b5551882bcefbd747d8a3bfc2c0a016fcec5c48": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e35a0ee1b94b23cd7d1313c574db8f49a6fc2b4dfe6781412dcde66b28178d62", epstein_exposed: "sha256:030b2d6ff1a94c0e7a578484553d38f69ab8a30f00608c2260fd647c5eb0dcc7"}, key_hash: "sha256:ca6f6d1b341ca6187931e5c99b5551882bcefbd747d8a3bfc2c0a016fcec5c48", last_seen: "2026-12-09"}

	"sha256:ca81c8ada3010bff133c8094f2dd4d3bd98877a1ebe7175b26d5b8dd43a08a98": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4134aed7f4d641b5078f796217b639b20f1fca3e6261e70065e6b624a4599b09"}, key_hash: "sha256:ca81c8ada3010bff133c8094f2dd4d3bd98877a1ebe7175b26d5b8dd43a08a98", last_seen: "2026-12-09"}

	"sha256:caac0e5f12ac406b4bab805f62864128f8439411a86cc0b2e80d48f580b9e14a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:55dc8079ddaa0d92b8556eb396e59263bd92616b97a61e69cfe093ff5038622c"}, key_hash: "sha256:caac0e5f12ac406b4bab805f62864128f8439411a86cc0b2e80d48f580b9e14a", last_seen: "2026-12-09"}

	"sha256:caef210743cb36836ea2b90daf5becc48de8d55a3463fc8e5f0542f2f8ebbd04": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:462ce4a906edc5c934344ad15d5219f0e8945a4eb43ae3bf99adce660ae3c0b4"}, key_hash: "sha256:caef210743cb36836ea2b90daf5becc48de8d55a3463fc8e5f0542f2f8ebbd04", last_seen: "2026-12-09"}

	"sha256:cb13c50e9197d02370a128168e53e49480a5c8dadedd955e84e5b0c09bd2be2b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:de501fd4bf03df901b5f0203c3e8a5c0e42542ad8cfb3a020367ee4830db0a6c", epstein_exposed: "sha256:74ed26a123619fd13dcf3e354995c69f557213c5eb994df6ca0bc2b86c853fa0"}, key_hash: "sha256:cb13c50e9197d02370a128168e53e49480a5c8dadedd955e84e5b0c09bd2be2b", last_seen: "2026-12-09"}

	"sha256:cb2744530c496ee005b0e20bebfb1cac8b55af145ed1746034ea11965802d0b5": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:37942885ac7920de11de1ba45b2111e68191546575d88bcd17b5dc56848b932e"}, key_hash: "sha256:cb2744530c496ee005b0e20bebfb1cac8b55af145ed1746034ea11965802d0b5", last_seen: "2026-12-09"}

	"sha256:cb32062dc3351b315b1ebeab0a1124c715e8df1662a5e8085ea5b864e1714f90": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:795efb4a79056ed7914f160b316ada9b0e877cb90423719f021661a57d55857b"}, key_hash: "sha256:cb32062dc3351b315b1ebeab0a1124c715e8df1662a5e8085ea5b864e1714f90", last_seen: "2026-12-09"}

	"sha256:cb45b3598fa2d02803d6d537d1faaaa4fd6104ed5d8d3f73af7cf19459e411a4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:525000623e9589ea76e1d7eef8389d642fe3c174e04c11f948f688aa2eedef0c", epstein_exposed: "sha256:9e58e036b7694f9195f0b3aeeaaa9b92818d721142de7ceda8d6e1009b196b34"}, key_hash: "sha256:cb45b3598fa2d02803d6d537d1faaaa4fd6104ed5d8d3f73af7cf19459e411a4", last_seen: "2026-12-09"}

	"sha256:cb4de2f925f320d3630a0dfdbd45f2e5b0ae3d6747c53b90a6993ed15376dd72": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:01ea4c48bc14c31479f3ae5a2a8608a756cb9eaedfa96448e7f4f96dd2dccfc1", epstein_exposed: "sha256:aa4d826f8681aafe5fc6ca7f4daebe68d172738f0d0c46051b7c096f243601f6"}, key_hash: "sha256:cb4de2f925f320d3630a0dfdbd45f2e5b0ae3d6747c53b90a6993ed15376dd72", last_seen: "2026-12-09"}

	"sha256:cb7cb5f5e850ee98e5d587750455aa34549c2835bd237464f4a4d207cfb53ed4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f82801d5ef06b2ea5c5829aaefda3b047887659696287d91818a9a90930a9ca6", epstein_exposed: "sha256:f98ab485d7c332c177d61ccd11cdafda004a502f52a6ca9c3ec525e572263ee2"}, key_hash: "sha256:cb7cb5f5e850ee98e5d587750455aa34549c2835bd237464f4a4d207cfb53ed4", last_seen: "2026-12-09"}

	"sha256:cb86bb4493a27712a313c7ca9aa6ac00e6e78c07d411d3511982cc9ddfe77ba2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a6b1a007e2417ef0fb757489206a2cc7b2021e42c53eea7250ec0a05c8ea5d2", epstein_exposed: "sha256:ff8776266e933f0cbee19b0624427068446623005ae21a2ba4d632d10f44a8d2"}, key_hash: "sha256:cb86bb4493a27712a313c7ca9aa6ac00e6e78c07d411d3511982cc9ddfe77ba2", last_seen: "2026-12-09"}

	"sha256:cb8979fc2e6772d0e8ca041d7604afc8867ba631b0dd78ecd7a0feafdd6f7001": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:713dc26271186dd4364a5c3a4d59728435a4de38ce175f6db38f01c0bac099f2", epstein_exposed: "sha256:528aa38bca4a4a5ec360392aaa58d23c1cd2dfe732cf6674c9018bbf6449b296"}, key_hash: "sha256:cb8979fc2e6772d0e8ca041d7604afc8867ba631b0dd78ecd7a0feafdd6f7001", last_seen: "2026-12-09"}

	"sha256:cba6da123b65e3812a49fc6190718b4fc7a096cc28c0f46fe68007373a54f99a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1e36b5c82fb7d2a7584cd7d315354fd6a673fb41dd2c0c2cff7bd8efaa96b080", epstein_exposed: "sha256:0d400d57d40ab1dd82600f6b6cf7600e69a8193941b1054f9d7fbc39239a54f8"}, key_hash: "sha256:cba6da123b65e3812a49fc6190718b4fc7a096cc28c0f46fe68007373a54f99a", last_seen: "2026-12-09"}

	"sha256:cbaf775eeb29ee76cb104819bf77b5db6fd87977dd50daa33a0dcda767454a70": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b6420ae53bd67cf76901aeb74d21283d5bf9f9994d2d2fb97ae0cf77cc8aa6c1", epstein_exposed: "sha256:3fa438f78ee4aa15a222c427f202095434c3925f8b2267d2d47d7d1faf58201d"}, key_hash: "sha256:cbaf775eeb29ee76cb104819bf77b5db6fd87977dd50daa33a0dcda767454a70", last_seen: "2026-12-09"}

	"sha256:cbbe5ed2a4edca371779cee831a4032cd55068c87dc0d9f1ee69c375c5c75616": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:75288cb456f4717b436bf1b21e2b9f3ba35f738b45c9efb7c606abc85356608a", epstein_exposed: "sha256:81e430c6c5290806bc36f88bbbc064db2e10e23554f154d5dc9bd00661e8d53f"}, key_hash: "sha256:cbbe5ed2a4edca371779cee831a4032cd55068c87dc0d9f1ee69c375c5c75616", last_seen: "2026-12-09"}

	"sha256:cbc045992c2d1792e5f15e644ff6e539a1708a3dd3f7421f3ca3780ecf43a78a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:1fca9f84b3afe9319a2a254e11668530e6416ebc38752b2fdae1e925588c6cef"}, key_hash: "sha256:cbc045992c2d1792e5f15e644ff6e539a1708a3dd3f7421f3ca3780ecf43a78a", last_seen: "2026-12-09"}

	"sha256:cbcfbe3a474cc2b7077eec65e4ac18358c217a182fd1c94e4c2a53d6a807c633": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:879002cb21d808538fd6545044cd8770c113d348ddc1674a1338e2bc33889a4d", epstein_exposed: "sha256:6734335369f64d960f0507dcca1b32fd04e974c0d00260a2473e0c05b24430c4"}, key_hash: "sha256:cbcfbe3a474cc2b7077eec65e4ac18358c217a182fd1c94e4c2a53d6a807c633", last_seen: "2026-12-09"}

	"sha256:cbeaadc7171c75e70e5b880eaf3b783da520f714a9b904ec479260bed7b029fd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:db7853ed148fdc93a5abb625a9dbb5016e3c25fc189bcb4cb41243d183b931a1", epstein_exposed: "sha256:0b2c924cd388baaf1d1648f08f8b20d35b184c455960dd50befdc2d5fa4fe4f3"}, key_hash: "sha256:cbeaadc7171c75e70e5b880eaf3b783da520f714a9b904ec479260bed7b029fd", last_seen: "2026-12-09"}

	"sha256:cc2b1d66357a7e703a2d7036265018e8d9cbf16431f070fb038fc3c37d706051": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:02455a58eddcd72c08f7151e4272d005e2cde64e1e62795e5d03a4296ae12722", epstein_exposed: "sha256:162e877e3f59d680b371d6a2d3e880d8b4ee5a1df0436b100ded1a54d8d15ffd"}, key_hash: "sha256:cc2b1d66357a7e703a2d7036265018e8d9cbf16431f070fb038fc3c37d706051", last_seen: "2026-12-09"}

	"sha256:cc34bbbbf39d5610ec77b731d54919648ded9ce6a5f399b8608fb7e9dc386a75": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5359484b0bee7a4e4d5d737394c41e6074a168cccb86090e8535dc175eb7e6e6", epstein_exposed: "sha256:3829d6f099892a0ae6b00603cfa63088dbed60cd922ac3da3bbe4822620d0592"}, key_hash: "sha256:cc34bbbbf39d5610ec77b731d54919648ded9ce6a5f399b8608fb7e9dc386a75", last_seen: "2026-12-09"}

	"sha256:cc603fd8ca290b1e52d02e5c1a654becda562e389df6a07ffaa5d2d1dda8d5a2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:27770a964bd0cea9f31d270ff08e5a2e6f1864f7d9808d8ad5083a1af3aa8d1b"}, key_hash: "sha256:cc603fd8ca290b1e52d02e5c1a654becda562e389df6a07ffaa5d2d1dda8d5a2", last_seen: "2026-12-09"}

	"sha256:cc63490decf4365906f57f1632894e4eaf9958fb8bd4fab04266355dbc10436f": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:cc63490decf4365906f57f1632894e4eaf9958fb8bd4fab04266355dbc10436f", last_seen: "2026-12-09"}

	"sha256:cc941f947748f443e09839ad0f821b3221a8af7129249eb50f0df703e0e4d9d8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a4850244d14b20d4a1e3555ea7bef528cfa735dd56e36aedfa52f14a327ebbb9"}, key_hash: "sha256:cc941f947748f443e09839ad0f821b3221a8af7129249eb50f0df703e0e4d9d8", last_seen: "2026-12-09"}

	"sha256:cca14c8ac1531d906fa7499be3ec114ff6985355ea721af255686e4eec3bf4b5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:7b9b3b51de32cf0c6bd7092ba9fbc9cc03d53f09861fa1fe7af6ac87739f9194"}, key_hash: "sha256:cca14c8ac1531d906fa7499be3ec114ff6985355ea721af255686e4eec3bf4b5", last_seen: "2026-12-09"}

	"sha256:ccb044af2d0bc26892fd04aab20f486e8f280aee7444281c50b1bbd3b09cc134": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:eee838283c5f26b1f06adbd6136d43968f40b918ab6a61b65b2115f45d43b3fa", epstein_exposed: "sha256:77b3856c7b6ceea4565b02015001de011cf182f389394e4da66a8c78b18a208d"}, key_hash: "sha256:ccb044af2d0bc26892fd04aab20f486e8f280aee7444281c50b1bbd3b09cc134", last_seen: "2026-12-09"}

	"sha256:ccc0c88d6569a364a6d2e1ac5a7008eee00b6df53b436c8ce11d1793155b4f17": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9525930a5b8ff6a159d566f89697e050be65cba2635ee2df8e08acd8df279856", epstein_exposed: "sha256:de44b35d7417b49e9b3d330558d863bded278518bb952b4f329fa63d19c17360"}, key_hash: "sha256:ccc0c88d6569a364a6d2e1ac5a7008eee00b6df53b436c8ce11d1793155b4f17", last_seen: "2026-12-09"}

	"sha256:ccd8d9b1a2d80f521c05804c6dc31d723136e4907e94d066ceef33503f89232e": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:ccd8d9b1a2d80f521c05804c6dc31d723136e4907e94d066ceef33503f89232e", last_seen: "2026-12-10"}

	"sha256:ccda684afeb5cd4f6af04bcb52f6dabddfceab60386118a7a7a7cc477f465742": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:88d4d344411d824735630e094cd3373ae7f23126e73b8f013ad09d5db7728167", epstein_exposed: "sha256:59395c378a38e88a76023e91bdb15ff8e4aa0ed98706efa0cb3dd2a5b478aa10"}, key_hash: "sha256:ccda684afeb5cd4f6af04bcb52f6dabddfceab60386118a7a7a7cc477f465742", last_seen: "2026-12-09"}

	"sha256:cd2128f46b6cb3b0d251e0a5f9fc2a285febdf5741c85ec4817971f187e3b367": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c76deb12513360228abd579eabe34d221b580b9d3266552f11edeceb6aa4a992"}, key_hash: "sha256:cd2128f46b6cb3b0d251e0a5f9fc2a285febdf5741c85ec4817971f187e3b367", last_seen: "2026-12-09"}

	"sha256:cd424d197289f0fddfd0f5fc09c6af76f8eec5896e88abbf5675c24461f71988": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a1d40b6d4705000bf3bfd84d55c0969f129b568229925dc9b5f3d45d2e96da63", epstein_exposed: "sha256:710511456157cd6ac5410711abf94b45a3b00a751e64fdf62d1dc40d21e63ae9"}, key_hash: "sha256:cd424d197289f0fddfd0f5fc09c6af76f8eec5896e88abbf5675c24461f71988", last_seen: "2026-12-09"}

	"sha256:cdc07d1722ebbedf567938bb90891dcbc67dd4a31f1451867256d00fb8ff0e6a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5f13d720c0d5c962f1596ba0d688067569b64c3bd3e5ea2c0c20b089be44e82d", epstein_exposed: "sha256:59e4bcfbf2486a0aa8847d16f0104a66eec50be5f1df3da29f9fd8ed1bf1b05a"}, key_hash: "sha256:cdc07d1722ebbedf567938bb90891dcbc67dd4a31f1451867256d00fb8ff0e6a", last_seen: "2026-12-09"}

	"sha256:ce1934d8878cffa47f31611b8344c4cdf039ed4fc529e069a0e3cbc6182edc6f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3feca806c8319f1a069893fb7c59730af67b5ac0a8a6447e10473f1ed9219c63", epstein_exposed: "sha256:e1160bc787bfb710f68964575aaa3e0b9fc5120e1b428800e99eb08833f03206"}, key_hash: "sha256:ce1934d8878cffa47f31611b8344c4cdf039ed4fc529e069a0e3cbc6182edc6f", last_seen: "2026-12-09"}

	"sha256:ce33b47920f5d6163b0d7ccf1d76d9afc5f40a72cd9428b2615898b5a62c14a7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a4850244d14b20d4a1e3555ea7bef528cfa735dd56e36aedfa52f14a327ebbb9"}, key_hash: "sha256:ce33b47920f5d6163b0d7ccf1d76d9afc5f40a72cd9428b2615898b5a62c14a7", last_seen: "2026-12-09"}

	"sha256:cec07c62d9d95c45f61d97bb3fda6d4be17bef4a34027edaade0df205ff5b928": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:49e9c8835b1fad5c3cb8add2b6a23c7cf8fec6ace5467d3692130c2700f7e3c0"}, key_hash: "sha256:cec07c62d9d95c45f61d97bb3fda6d4be17bef4a34027edaade0df205ff5b928", last_seen: "2026-12-09"}

	"sha256:cec6999000b74e717813e143ff04516bc4713c03e37577f94a856df6c768784c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b45595a08351e5e9c12133e68daab43c10a2a2114e1148a78e90e573e445253b", epstein_exposed: "sha256:c235e2082eeaed00951b30cb41b59725733e283cdcbef54d34180e081b5db9aa"}, key_hash: "sha256:cec6999000b74e717813e143ff04516bc4713c03e37577f94a856df6c768784c", last_seen: "2026-12-09"}

	"sha256:ced2547965d8dff2fb3b0d862f453ff4231a51c42b322a6bc690cd885359475e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:27df4dea83ddb18117a2ebb87bd9083ed256defe5a033c5d70070c88386bf3ca", epstein_exposed: "sha256:26ed36eceaa3e4874605789d29d4991c4e13c33abe2231dcdfbbef7b2d6793bc"}, key_hash: "sha256:ced2547965d8dff2fb3b0d862f453ff4231a51c42b322a6bc690cd885359475e", last_seen: "2026-12-09"}

	"sha256:cefdb13c8717f22fcacc305431de1beade42fae017b4848e58ac1d67e3f7c835": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2b146b9214e3b59263cbe56b0a193b65818153c2dc78403fafda914450a80b95", epstein_exposed: "sha256:6d75cb12d7599fd8d9f30ae02b0656c1d235ae6f817ec77059f19f8072b80b6b"}, key_hash: "sha256:cefdb13c8717f22fcacc305431de1beade42fae017b4848e58ac1d67e3f7c835", last_seen: "2026-12-09"}

	"sha256:cf031078b800bdc507f4d6e70d210f77b3f4d9e58ea74c9d3d37a752a253e4e8": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:24470c95b0f425ba986f5695d84d1739603dea028af9c7560fce58e252fac153"}, key_hash: "sha256:cf031078b800bdc507f4d6e70d210f77b3f4d9e58ea74c9d3d37a752a253e4e8", last_seen: "2026-12-10"}

	"sha256:cf167d2f1b1e4dde59916f2a4626c9ad41cb0c3a94229e495d6f64bcdfa559fb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d9c0dcd75aa8fd5ac2ba88d514b193b47555e29ef2c42023e5ffad18cf064bc", epstein_exposed: "sha256:3d8d54aa7a3dee544db720755602a1fec6137dee448b55439c9d17123dbd919d"}, key_hash: "sha256:cf167d2f1b1e4dde59916f2a4626c9ad41cb0c3a94229e495d6f64bcdfa559fb", last_seen: "2026-12-09"}

	"sha256:cf79cea51bc4e240d152ea719e898a87440963a555bdbd2d3f958fd90f9f76d3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:860c30df104e2f5cc3cf8065916c93557e302e65cc052b30ff9e97bb8dca73ad"}, key_hash: "sha256:cf79cea51bc4e240d152ea719e898a87440963a555bdbd2d3f958fd90f9f76d3", last_seen: "2026-12-09"}

	"sha256:cf7b39fdccb6350309299da15c29c7eea8a48c80c115b6eb90308796419119af": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e626eb654455b146ed3c0cf5c476129650fb603250ef8d1c84bda6ba844b34b8"}, key_hash: "sha256:cf7b39fdccb6350309299da15c29c7eea8a48c80c115b6eb90308796419119af", last_seen: "2026-12-09"}

	"sha256:cf9fb57424595eb9e2a055fd83263c7b2c10c0fd5a6a321219b5575436f141b5": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:cf9fb57424595eb9e2a055fd83263c7b2c10c0fd5a6a321219b5575436f141b5", last_seen: "2026-12-09"}

	"sha256:cfb47dcb8aacd8297740d5bafe97cca2e4272d8ee24a8b8ab9a17aaa6297cfb7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c17836df0b73ce54bcc760433e523e80b715910ff7b98b716719a782bd8dc376", epstein_exposed: "sha256:ce1b9708a13bb284ac39d7bc553290b0da082051db9c9955c4f655e14bb68211"}, key_hash: "sha256:cfb47dcb8aacd8297740d5bafe97cca2e4272d8ee24a8b8ab9a17aaa6297cfb7", last_seen: "2026-12-09"}

	"sha256:cfe33c01ffba7d3b6139a4c6096448422172617252218be2b5603f7ba4c43269": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2ab9375d6628d26f3e47050d436ec248ef3b74a4eb7553654d38d7d5b60c5915"}, key_hash: "sha256:cfe33c01ffba7d3b6139a4c6096448422172617252218be2b5603f7ba4c43269", last_seen: "2026-12-09"}

	"sha256:cfe9a753f3d0fee89bccc2416ca4f49b179aa6ac716bc58bfbe270a16cd5c428": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9205249bc316977aab3a43f25571a84ea02c2d18597275f8b74ccf24ec707f0f", epstein_exposed: "sha256:8609ab70e2fcf575f7d1f27d38bd32367de2ff2ab550ac9aff3700384c28d8a1"}, key_hash: "sha256:cfe9a753f3d0fee89bccc2416ca4f49b179aa6ac716bc58bfbe270a16cd5c428", last_seen: "2026-12-09"}

	"sha256:cffae571d87775bcb62eaa4d7a54fbd670c5301225fbfff86de0e9cf6e60d6bb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4227eab9d75988efa6edddb7329adc8def0cc5f7e47a1f6bd8ad10a10e86276c", epstein_exposed: "sha256:f0cae6c10efaf99892936f46ab1bee6d4759897841473beb2725cd58c10b74e7"}, key_hash: "sha256:cffae571d87775bcb62eaa4d7a54fbd670c5301225fbfff86de0e9cf6e60d6bb", last_seen: "2026-12-09"}

	"sha256:d005ae672542289cc18b5a865dc96fd81e92f76954c5e4dbdc4f39120e6eb841": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7ce394c0c2437517c093310325548d66b00f944332bf4ebc89c4340cfc3ac913"}, key_hash: "sha256:d005ae672542289cc18b5a865dc96fd81e92f76954c5e4dbdc4f39120e6eb841", last_seen: "2026-12-09"}

	"sha256:d03adcd401a6027b1e32188e250866be4948972650917b30df647d6050fb0191": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:3e7d2274b36670e29116b8f36c6df767cca67a7af26f60d46e95fc5edc0d99b4"}, key_hash: "sha256:d03adcd401a6027b1e32188e250866be4948972650917b30df647d6050fb0191", last_seen: "2026-12-09"}

	"sha256:d09f7495429e4d52eca2f16afe3f8057f9dc1394970a3dd169964a1c9ac6ecbd": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:de167e154360d4e4d9ec818cad09aaf4d9abc4e1d043be5cd2d040da6a3ad630"}, key_hash: "sha256:d09f7495429e4d52eca2f16afe3f8057f9dc1394970a3dd169964a1c9ac6ecbd", last_seen: "2026-12-09"}

	"sha256:d0d89cb75bd783978256e23608e2af72fbb5383da497be2a430e8ddf4ff42021": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8b241347518428583e493bf9d2bb000ac5feb9170264b12a55e518921374d7af"}, key_hash: "sha256:d0d89cb75bd783978256e23608e2af72fbb5383da497be2a430e8ddf4ff42021", last_seen: "2026-12-09"}

	"sha256:d120c016dfb59c7cbc9a34a3a9ca7b2c5412d64f6b2ab0b259bdf85c80a0acc7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9a80d74153429178ad33b1ef6bf3287c3c87ecacf00684ec3e39ca02d75c7e75", epstein_exposed: "sha256:3a6d57180345772dfc24b62dc1302ef5bf930f881f6bac706fe7931c1a2f26a5"}, key_hash: "sha256:d120c016dfb59c7cbc9a34a3a9ca7b2c5412d64f6b2ab0b259bdf85c80a0acc7", last_seen: "2026-12-09"}

	"sha256:d126da246ee808d25a5397e87fc96dc695b04356a3b96f9ad572b68a43f5c457": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:694bd3906515db98ad891fe42eb8421d8c1e13bc4bdb05d6b5a304fd2da92822"}, key_hash: "sha256:d126da246ee808d25a5397e87fc96dc695b04356a3b96f9ad572b68a43f5c457", last_seen: "2026-12-09"}

	"sha256:d1276c22a40a65861428abb81a44b9be1a7b4c4471f7d11df841e7cff0524be3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d09c815372b0b5ac95ced231fd5d78f83ca98d13ebb4cccb6353356ddf55f1be", epstein_exposed: "sha256:b189c7f108458a4e4644ae07203c988de6f8f8bc9ea7e5bcc06dcfebab5bf0ed"}, key_hash: "sha256:d1276c22a40a65861428abb81a44b9be1a7b4c4471f7d11df841e7cff0524be3", last_seen: "2026-12-09"}

	"sha256:d16a04d6a7e94c4abfe94ed2f1cc0306cfc55950f213221ffca2dd9c62e2b45d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2d45173d35b3c67ba76657d2c918acc3c926d04e47a2f07d2b693680ff09c386", epstein_exposed: "sha256:e58f17498db6c62a576f86af9820c7851ba1598cc450952c97593c70405e3003"}, key_hash: "sha256:d16a04d6a7e94c4abfe94ed2f1cc0306cfc55950f213221ffca2dd9c62e2b45d", last_seen: "2026-12-09"}

	"sha256:d16e5e48a6a9d9b41aeb42a192d249036a5d3253d0153d0973bea873c69da17e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b662c4df8b3a13a3cf15ca334c0d3af78662af8700a2576e99f80595e4cf942c", epstein_exposed: "sha256:35b1caade8893f7567a76f3a47976ca2ae15c92c1385ddf1a65707a3eeeb24b1"}, key_hash: "sha256:d16e5e48a6a9d9b41aeb42a192d249036a5d3253d0153d0973bea873c69da17e", last_seen: "2026-12-09"}

	"sha256:d172ec555601b1cec62c51e92a664ea8ad4ff9e7952e34fc7ea01c65a7335ed9": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:355e282ec6071d77f350adf8e8ac862c7cee2679c53232f2407ed10a83a7fcbf"}, key_hash: "sha256:d172ec555601b1cec62c51e92a664ea8ad4ff9e7952e34fc7ea01c65a7335ed9", last_seen: "2026-12-09"}

	"sha256:d1914700e1146b588a5030ac49e71862cab00d6645e6cc3edc0b7e1671a626aa": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:87b53953c1a9191c37f72d9919b44527638be18bb3af9e2f605a3a21d8781310", epstein_exposed: "sha256:fb7abedb383adf7157408220240e5889ef699e9f336ba4f6554820f01c7db9e9"}, key_hash: "sha256:d1914700e1146b588a5030ac49e71862cab00d6645e6cc3edc0b7e1671a626aa", last_seen: "2026-12-09"}

	"sha256:d1b5f6359d943196708afae74f183a438ea7b2686a7fe379771e70cb643f8eaa": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:48691a91d6e2ae5d428f61620c41ce88828f16a97e9464744774bade1328571c", epstein_exposed: "sha256:dcbcdb830a1019b310f71215c5c8441e553fc60e4780ff22cba4cb7bf1608e02"}, key_hash: "sha256:d1b5f6359d943196708afae74f183a438ea7b2686a7fe379771e70cb643f8eaa", last_seen: "2026-12-09"}

	"sha256:d27661f6bc265a9df9360b724a4b55bc4003d105ea400ecf768d0e718caa3d2b": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:d27661f6bc265a9df9360b724a4b55bc4003d105ea400ecf768d0e718caa3d2b", last_seen: "2026-12-09"}

	"sha256:d2f08377e26e0a9c39a1e67a3f33f24d19cf106b7f83956f0fc2b20cb9423ccd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:417d0eed5d3236296bca727ec1905052fb7b6763267ba283d3d790d6f94457f2", epstein_exposed: "sha256:d4ba577fbe17d2ce8c255811dc88f197f2032c558be0d86d5ed64f01b916586c"}, key_hash: "sha256:d2f08377e26e0a9c39a1e67a3f33f24d19cf106b7f83956f0fc2b20cb9423ccd", last_seen: "2026-12-09"}

	"sha256:d2fe3016e2a58811056310531dbd76308d302b89ff64f9b791f404f283285d3a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ebdbc12c31cebf1de99b773b381ab2bf150a7f79fef40aee8e58ae6fd99c6b71", epstein_exposed: "sha256:73b1fe558168566d86ee1d49feda9bcc1c7e1fa991c7a050f5e3ba24be904b03"}, key_hash: "sha256:d2fe3016e2a58811056310531dbd76308d302b89ff64f9b791f404f283285d3a", last_seen: "2026-12-09"}

	"sha256:d32953fc25b31566335dd6818d4754f7ae692032620aca0cde67fea47e9ce675": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:80d36e8a332d34309797c8f9e88e5e82494f79924df54a718fdad259fabe02d3", epstein_exposed: "sha256:5fd13ced1e61105d0061602eca409c4d2104ecb0be62fb7db2620e83b1dc8679"}, key_hash: "sha256:d32953fc25b31566335dd6818d4754f7ae692032620aca0cde67fea47e9ce675", last_seen: "2026-12-09"}

	"sha256:d342e190b62fe471ce16a46e4e1d462b946267b2caa92b6f2977d075b0e495f0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:477d97fe9209d1383b3b371265faa9444fdce98357434ff4c63049fd769852de", epstein_exposed: "sha256:f968bc744b66af29f7639a5c82c824eca13dc54356c82fd2c8c0aac8d99babc2"}, key_hash: "sha256:d342e190b62fe471ce16a46e4e1d462b946267b2caa92b6f2977d075b0e495f0", last_seen: "2026-12-09"}

	"sha256:d352de54316edfec5a60651c79d30c1184216c74915046af067fd6b76b10fec1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:82555edf7d3232212be552f5c0b23e79b555690e024f65dca4b9af041e07546a", epstein_exposed: "sha256:327dca55d5c6b874a26f4353984a9c5b300e071ff1e6f8bdce70f377b0da23e9"}, key_hash: "sha256:d352de54316edfec5a60651c79d30c1184216c74915046af067fd6b76b10fec1", last_seen: "2026-12-09"}

	"sha256:d3841167406aef0ec76317836cb934367bb5e3d2eb7d02dbfeaa0f66982e69c1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f6db97592024565546882c8a48699ce519ca0051f21ae50c97782b0894fd353e", epstein_exposed: "sha256:2ce572b7cd8c1fdfc65f5efdd7ab9af24f5e6a44e5090fdfad11dddcb6beb011"}, key_hash: "sha256:d3841167406aef0ec76317836cb934367bb5e3d2eb7d02dbfeaa0f66982e69c1", last_seen: "2026-12-09"}

	"sha256:d3b009e3404c45cad7db9e51f55154a0f5e9d22147d1570006868d2d29362838": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ced3a2083be07b5f56aa3d97a9025a694ccd0c29161a255773e0127cd0e8cfea"}, key_hash: "sha256:d3b009e3404c45cad7db9e51f55154a0f5e9d22147d1570006868d2d29362838", last_seen: "2026-12-09"}

	"sha256:d3c08245eb6ba4e003309df9b03ebc5b6503b6477b93174e5c7b3921f34dce86": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6a42b70dedeff2a3e8891889836f37ab3deb9318138717aa81829ab6dc4ce0ce", epstein_exposed: "sha256:84f577d6a0c0085e69c7dc58cad3feda239985ed3c65523cae774193f1f6891e"}, key_hash: "sha256:d3c08245eb6ba4e003309df9b03ebc5b6503b6477b93174e5c7b3921f34dce86", last_seen: "2026-12-09"}

	"sha256:d3cb1da0e04130271ce7c68c7a5f23951099c8920334806df6b9f25c367b94ef": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ccf4818252d055456b26a33dd103c4eb3b2085d5f7ce75387984b564b318452a", epstein_exposed: "sha256:96391e8801960640c5ba60cc3150e50168554df20f4a8dbde3bab1b455ac5843"}, key_hash: "sha256:d3cb1da0e04130271ce7c68c7a5f23951099c8920334806df6b9f25c367b94ef", last_seen: "2026-12-09"}

	"sha256:d3d3a4634c64dfbd185d32d5a1dcc3a5cc0ec60a148a94cfa4e4bf431ad82469": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d819ca9aea9ee9244e957afe3bcc6fd0dacd99dbf2dfbae61400d388d36f81da", epstein_exposed: "sha256:3a4fa24dad82f046f335a2adbe7e8e2fef606d70b0eb296cfd5d1f2d41d468a7"}, key_hash: "sha256:d3d3a4634c64dfbd185d32d5a1dcc3a5cc0ec60a148a94cfa4e4bf431ad82469", last_seen: "2026-12-09"}

	"sha256:d3df93d03f9f24e61e7dd727894a0f39922f771729c1a86515b1fe3e899f0e7e": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:06f1107ce4c91682a874addc58490d6f0a41c398e6a6ea5b9456e9ef1e6a0426"}, key_hash: "sha256:d3df93d03f9f24e61e7dd727894a0f39922f771729c1a86515b1fe3e899f0e7e", last_seen: "2026-12-09"}

	"sha256:d413adab2d30a6ba96c9457cc66990a54901c8ef3d4d4fb3a7ecd817816d15d4": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:563e1375c9c67a284498649a4445eeef6b3786e819a3225ae243b22c809256a1"}, key_hash: "sha256:d413adab2d30a6ba96c9457cc66990a54901c8ef3d4d4fb3a7ecd817816d15d4", last_seen: "2026-12-09"}

	"sha256:d41d3fca32f737feecb398ee946fae1a27d73a1c1493a138f480433d8f974b22": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3e1d22da1133535b0e709fe2984b65e5dcf0c4d94202114a32363879a448acac", epstein_exposed: "sha256:a13608e9a3f0d102ed6916bfc716bca4d1528fb68dbea95ea3cb9b69c4a1b264"}, key_hash: "sha256:d41d3fca32f737feecb398ee946fae1a27d73a1c1493a138f480433d8f974b22", last_seen: "2026-12-09"}

	"sha256:d424595f029fef1cb00c20b48013751235ddcca5aa3c9a90b2d48677a83c5a31": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:082c527376358f8541b1d743eeb25a44890b0dfb66184b529ff5ca77c7d17dcf", epstein_exposed: "sha256:9611848ac7359f8af37c421ccf371ec375e66a060bec8341720cbb8de2d1236c"}, key_hash: "sha256:d424595f029fef1cb00c20b48013751235ddcca5aa3c9a90b2d48677a83c5a31", last_seen: "2026-12-09"}

	"sha256:d429120582bbd2cd859bdb6188ec8deb25c66abeaa020f59ef5b56c8edfe5b45": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b0b8b86c1561ca4cbc7ee8f1ef637fdf2704a49919aa20f02851efb2590b1b7", epstein_exposed: "sha256:d1e61678626413c5e4941c85ba5872e4e1383fb584ad15632ff67ab086336114"}, key_hash: "sha256:d429120582bbd2cd859bdb6188ec8deb25c66abeaa020f59ef5b56c8edfe5b45", last_seen: "2026-12-09"}

	"sha256:d4401ecfecc0927c1d80028100543865907d9c29365d9e016b7a501e1b2c34ec": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:aabd0e5e2f3d4637ec165c9b7669da0d2675bab1f3b8531b97b731be7036f3e9"}, key_hash: "sha256:d4401ecfecc0927c1d80028100543865907d9c29365d9e016b7a501e1b2c34ec", last_seen: "2026-12-09"}

	"sha256:d451d0541567524be5998540baef6200b07b0e3f8e25a9ca808b7ec18d592077": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:bca19c5dea608f196fbdc60e401121e837d69ab696a156803deb09240307b6d1"}, key_hash: "sha256:d451d0541567524be5998540baef6200b07b0e3f8e25a9ca808b7ec18d592077", last_seen: "2026-12-09"}

	"sha256:d4c9689615c4356289c43b2de92e908d5ddc209b157e11684a551ef67d0c5ce6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aa0f96b5046814060d49e15c05a4740d3263cfa3786362acef5b7f0c663c9e0f", "doc:house_oversight": "sha256:10a6d6594fa95f6a8fb54507cd47431e2fdc877a98e7d7a438b53a5fb55a1d85", epstein_exposed: "sha256:45ff11f173b18ffd4d12b75dca366446183e11d52a7962f027c7ee52ae0bd786"}, key_hash: "sha256:d4c9689615c4356289c43b2de92e908d5ddc209b157e11684a551ef67d0c5ce6", last_seen: "2026-12-09"}

	"sha256:d4de1048454f948dcb5103c73f51cdff4175b67142fac48265fa376a54c7c278": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5cc35179e8cb184ea5471107d878bc466b7fd4b164251cbda0d875ec00b5000e"}, key_hash: "sha256:d4de1048454f948dcb5103c73f51cdff4175b67142fac48265fa376a54c7c278", last_seen: "2026-12-09"}

	"sha256:d4e419f3a7ab294cf03a003f06f2d364edb1a98ebdc3e9d1a1f2b94299fec784": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f8990f2d8f0c387d21d0d29c0ea4e5de03e045f0679d80add7b9d8d865494a38", epstein_exposed: "sha256:0970c197990be30c6a91aa6db6b1b889b4e20afc1061e3a5c6e62e48fa87196b"}, key_hash: "sha256:d4e419f3a7ab294cf03a003f06f2d364edb1a98ebdc3e9d1a1f2b94299fec784", last_seen: "2026-12-09"}

	"sha256:d4eaca0472181e912ce581fa770a79d3fc644d5773affaac9b46f20ac0059342": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4c9ec2a4bbd76888d3131e6b04ec404e4a39ec3e6307f9dc5d7795dd7fb4ef88", epstein_exposed: "sha256:ecb2502026c9017de797bc0ff693a1529ce10185d6bcd5c4034b5e5f19b6ee21"}, key_hash: "sha256:d4eaca0472181e912ce581fa770a79d3fc644d5773affaac9b46f20ac0059342", last_seen: "2026-12-09"}

	"sha256:d4ef871fac753d3068d0a6c39e6782aa188508f4f5a4c92fc92f57051e1513e6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:58e129397aecdba073e8c1df269df76f79a243b1bb91db939c2761abfbe140ab", epstein_exposed: "sha256:c13b27b91138c264670ac7cf10c93ec81ecc50361ce54bd5acf14f768ccdefa3"}, key_hash: "sha256:d4ef871fac753d3068d0a6c39e6782aa188508f4f5a4c92fc92f57051e1513e6", last_seen: "2026-12-09"}

	"sha256:d5036fb08794a5c9728cf44d5f1bf61098281c9368ff0f1e99fd20d926b80b79": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:160c7036b8285a3a723f5f1c5c58c6d0de1f11ed8d1c19e0c16b26007e55563e"}, key_hash: "sha256:d5036fb08794a5c9728cf44d5f1bf61098281c9368ff0f1e99fd20d926b80b79", last_seen: "2026-12-09"}

	"sha256:d505666f796d8b8e44895d17b0fd4e4379a0556a3a711aaec3f3a599b78b61e0": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:d505666f796d8b8e44895d17b0fd4e4379a0556a3a711aaec3f3a599b78b61e0", last_seen: "2026-12-09"}

	"sha256:d51120b0f4cd9d615374578f0e00494240f63b981573987221cfed941f93546b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aa3136039b54e4bb3e163a308b177a8634e9310e0c323b180c2900840017ff28", epstein_exposed: "sha256:91858be7e4e195cb853b14afd6ee598802c8bacc0a14dbeedd3143103ad667ca"}, key_hash: "sha256:d51120b0f4cd9d615374578f0e00494240f63b981573987221cfed941f93546b", last_seen: "2026-12-09"}

	"sha256:d582e088460d372b62d404001279cd4972fe74fe35bbc5bd0d70c3b715e191f5": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:d582e088460d372b62d404001279cd4972fe74fe35bbc5bd0d70c3b715e191f5", last_seen: "2026-12-09"}

	"sha256:d59a6cf091235037a4c717abf0e77794ef34c1793abd745349a893f6a40081fa": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4bfecbb2f082d51a7459c394954cd9962aeb6bb3b6ae7e8839bd640e0db77bb8", epstein_exposed: "sha256:fcb9cbabc4bfbdfc1aa25802c0454bd395fc2d0d41c628353d1e695510b2766c"}, key_hash: "sha256:d59a6cf091235037a4c717abf0e77794ef34c1793abd745349a893f6a40081fa", last_seen: "2026-12-09"}

	"sha256:d59bd84c261a4c8ccf6abaab4a6bda5b1850d344eace7853d04966d90266f451": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0e6954340b0425d3b7cb9ee69c37cef8dca5048984ff975e52b5e2aafff4884c", epstein_exposed: "sha256:13a51037d77357fb466a3f140d31ac8fa16f623716b387e46bbfd24b22233dec"}, key_hash: "sha256:d59bd84c261a4c8ccf6abaab4a6bda5b1850d344eace7853d04966d90266f451", last_seen: "2026-12-09"}

	"sha256:d5ecc06e210014b7c4f582ec47bb6134b6480e6576b9aced11cd967f266b1cab": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3a9924f787853afb78119393c9e560df1a83d081d9b02b85b0d760b88f9442f5", epstein_exposed: "sha256:1f08a3ba8d29e95b56be4944ec3d9410171289eed91741ec58537d40d847b80a"}, key_hash: "sha256:d5ecc06e210014b7c4f582ec47bb6134b6480e6576b9aced11cd967f266b1cab", last_seen: "2026-12-09"}

	"sha256:d5efadf785eba488fce8dcbc1e27c264e865759041861c361a589540f0d61a8d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e5326a120736bcb240e4b0ebc8d6ef73b497752700ea263fe5525d7b1118720d", epstein_exposed: "sha256:5d2444677faa1382a56a1535a056d5bb3f58790720b50a1c94381f2ba5925276"}, key_hash: "sha256:d5efadf785eba488fce8dcbc1e27c264e865759041861c361a589540f0d61a8d", last_seen: "2026-12-09"}

	"sha256:d670804453de94b9a69d237866a157dade2f846de8c39887d186119b7f2275a5": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:d670804453de94b9a69d237866a157dade2f846de8c39887d186119b7f2275a5", last_seen: "2026-12-09"}

	"sha256:d6723e062b5e9d9b1653a4e4efa8274939b8ab26a67b98fca525aeb99c309d01": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8e3448e472820543a1e958ad2dd6f8de91b0240ce532f5ffe2168ab3e873af36"}, key_hash: "sha256:d6723e062b5e9d9b1653a4e4efa8274939b8ab26a67b98fca525aeb99c309d01", last_seen: "2026-12-09"}

	"sha256:d68bc10c47ffdd027b6ce42b0b460e22e846b8ef02660705cba4a0421b12d1be": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d5598834a2aec982677a87f613258a29ca347d1633a5bc2177a820d279b3bd7f", epstein_exposed: "sha256:e77ca626abac4f402bf384bde5941b59b41f80403f3b61659224554246258ae5"}, key_hash: "sha256:d68bc10c47ffdd027b6ce42b0b460e22e846b8ef02660705cba4a0421b12d1be", last_seen: "2026-12-09"}

	"sha256:d6a63a286672a4ddb93f38a41c61266fc3505a9bf2fb5d1acd6fc470df1a62bb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6b0227196692cfaa7f23bc04629331a57e746333a4981b0f422b4883c6c360c3", epstein_exposed: "sha256:0ab599b2edf56a460fb1649389342103e17a47a97cb7e1ed995e6ef486742a1f"}, key_hash: "sha256:d6a63a286672a4ddb93f38a41c61266fc3505a9bf2fb5d1acd6fc470df1a62bb", last_seen: "2026-12-09"}

	"sha256:d6ab5ea3807d3be47478489783f6bda25a3aff1536a96da48256513500d3d330": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8d9e10012d20465afb242b7f1031fbba51c7d5dff7bc2da1830ef1ff7ab583c8", epstein_exposed: "sha256:8835abda6f3efcc3471bd8c08c9bbfe6feca729785de0600a69f76c13d72b4af"}, key_hash: "sha256:d6ab5ea3807d3be47478489783f6bda25a3aff1536a96da48256513500d3d330", last_seen: "2026-12-09"}

	"sha256:d6b69e64d75b6f56ec779d3648663dd4094c02862c41b9599241abb136db120f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:66b68f57afd123a1a6f0e4294a252f933cb20f839a25d2552f37840250ca384f", epstein_exposed: "sha256:2bfb61d17d4c9e00ac91a4737591e2608c3678bbc8aaa500e3d24fa2411d990b"}, key_hash: "sha256:d6b69e64d75b6f56ec779d3648663dd4094c02862c41b9599241abb136db120f", last_seen: "2026-12-09"}

	"sha256:d6cb433321bb5bba45c4b4f9bdfbb3d49bfac240f54c70c65d09470d1692eb87": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4c5b77d4d2bd4c3e198e97a00857486e4d2d310db1dd1bbf499e475aaccfb0e9"}, key_hash: "sha256:d6cb433321bb5bba45c4b4f9bdfbb3d49bfac240f54c70c65d09470d1692eb87", last_seen: "2026-12-09"}

	"sha256:d6d06e224b39076385931fc32e3a768a754525a99b5d29fe53ee758efab30628": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1ad4fba0b3f37c29bbe98a172be693fe30d74f94a70a96b007572e5c8ff0393c", epstein_exposed: "sha256:13cc3e1a20a148fd3ff1614c7df3a098ac98cc0231bfe802be24685f944cd3ac"}, key_hash: "sha256:d6d06e224b39076385931fc32e3a768a754525a99b5d29fe53ee758efab30628", last_seen: "2026-12-09"}

	"sha256:d6de3c6d7de2b06e1478e1172e20dfdeb77686425b9cbac94987fbbe05e690a0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a00bfc11323b2606fef5007507d0577e74b44e4100db268ff80e4444456b0c6a", epstein_exposed: "sha256:daabd4a1cacf9d57873407cf467fc118cdd71c8b2edf793e889b17605c8c6ff4"}, key_hash: "sha256:d6de3c6d7de2b06e1478e1172e20dfdeb77686425b9cbac94987fbbe05e690a0", last_seen: "2026-12-09"}

	"sha256:d6e7753e38d8640f1a951c58d3bbdabac0021327cbdf6d9cadea503257dc6116": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:00bee7ed37b83f101ac7c28b9b4e84783d52dd2d43edef635d8ee0ebfd3a489b"}, key_hash: "sha256:d6e7753e38d8640f1a951c58d3bbdabac0021327cbdf6d9cadea503257dc6116", last_seen: "2026-12-09"}

	"sha256:d6f869277b6ee6f09acf53e8c9fa760fe6c1994240ebc8c795f06941ccda9c51": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3d7d3572c265fca825bc3eb2de7004ef1217d6eba04b06ba18088ce69f61f92a", epstein_exposed: "sha256:e86c18dceb9b8b16c060dbab40fdabae04f24cb8f500831eb5f56237a9b409e1"}, key_hash: "sha256:d6f869277b6ee6f09acf53e8c9fa760fe6c1994240ebc8c795f06941ccda9c51", last_seen: "2026-12-09"}

	"sha256:d714e2e891958ec455db8b2ba5f2423b9101a855217b4a8bac2cb5c3e38ccadd": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:359d228cbf9a2226fe5213750e06061d8bbff43a01a5721841f10f44b6fc8b77", epstein_exposed: "sha256:c42f77a43355dc945a41c1265b04ce4d7d603517e10a33721aba7cb0551f1e15"}, key_hash: "sha256:d714e2e891958ec455db8b2ba5f2423b9101a855217b4a8bac2cb5c3e38ccadd", last_seen: "2026-12-09"}

	"sha256:d717443779fd125e906d28629402e1b93b647530d839649b8b47e83ba5ea6be2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2f50c9b1e5202a82c23be2c45db01f12d3e58bdca40949b081fa479ff68cb5fe", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:af4436bafd0856fb1591d9097188a523c02418eec0715e1546c8d32d60f7f600"}, key_hash: "sha256:d717443779fd125e906d28629402e1b93b647530d839649b8b47e83ba5ea6be2", last_seen: "2026-12-09"}

	"sha256:d7756783020d80887fa95cd627dcef428831ff7399969a8ce8c4e324fd1376ca": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:2475cbd1efd100d878ba75242d56696beea95fc775b851317170a4653549b571"}, key_hash: "sha256:d7756783020d80887fa95cd627dcef428831ff7399969a8ce8c4e324fd1376ca", last_seen: "2026-12-09"}

	"sha256:d7ff6c375bc9cc8935be29ef64eb62082372ac0470fdc6b22e6673131c85b43c": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:d7ff6c375bc9cc8935be29ef64eb62082372ac0470fdc6b22e6673131c85b43c", last_seen: "2026-12-09"}

	"sha256:d82eb6be4fb0f10304379762254c0f60e68e3f6f9d3294b0272fc49142abc0f8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:96c5a0a5104b94d0916fcbb2aba60ce2d4404fbe6881952bbc30df85bd1b9032", epstein_exposed: "sha256:a543436223e1b97a394dec6e1335d711a037a63999550e8903685a2849b293cf"}, key_hash: "sha256:d82eb6be4fb0f10304379762254c0f60e68e3f6f9d3294b0272fc49142abc0f8", last_seen: "2026-12-09"}

	"sha256:d844d7c3f8622f042f5190297da659766d13729947908714a3659ce5bd21b0c1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c1829ad2cedbe344eb105191263402942411df75a30d2f935af646f981bca8b4", epstein_exposed: "sha256:959f6ba534cf76b0c2c1c1cab7acb4322b86e7cde19d13c84e4dc08a59c2d73d"}, key_hash: "sha256:d844d7c3f8622f042f5190297da659766d13729947908714a3659ce5bd21b0c1", last_seen: "2026-12-09"}

	"sha256:d8bbaf61255d619fd27d9f5ccd52cca4fcce31c5e08a1191baea169e20c32243": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4b710ac515c4c509d3e0bd077a44ed02dfe2f4f8a261926e41973eb9b7be8a3c", epstein_exposed: "sha256:5a742245a4e34f2611137ec2ac76b9b265ecd66afc466870deeba3a543ad82ee"}, key_hash: "sha256:d8bbaf61255d619fd27d9f5ccd52cca4fcce31c5e08a1191baea169e20c32243", last_seen: "2026-12-09"}

	"sha256:d8e098dbd188677b9402a218a73e1494c3ccf7596fc366b22ad7652ce75d325a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:d8e098dbd188677b9402a218a73e1494c3ccf7596fc366b22ad7652ce75d325a", last_seen: "2026-12-09"}

	"sha256:d8ea6a56819fc14037ce26bd412f4de3b8824609ef4e5f158ecb7831f2429209": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:57a47d58ab347f51422359f766bb1feae757d72016fd2a5cf3d808c089104bae", epstein_exposed: "sha256:c7e806e519661f1f18ba4a081ea7931ac35acf06826733814dfaf0d7807853d1"}, key_hash: "sha256:d8ea6a56819fc14037ce26bd412f4de3b8824609ef4e5f158ecb7831f2429209", last_seen: "2026-12-09"}

	"sha256:d9188778f5bee8012d183f01b693eed0c06b5d8cbed527cb171295c07f94fe82": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ccbb8325e4aeddbdcbd796ef31a06cccda5dc8c8c57780e11d4396f856dbe2bd", epstein_exposed: "sha256:72ac2d814f41fba6e80a1b1cd0c44a0ac16e7047552119e52c9e11efa57c3b86"}, key_hash: "sha256:d9188778f5bee8012d183f01b693eed0c06b5d8cbed527cb171295c07f94fe82", last_seen: "2026-12-09"}

	"sha256:d92ce1ffe0666b31f103f36282add74e989880ab31ee0a5c9dd8c534802615e3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dfbc54cf45b73d5cc6235a648ce9f79d454cbabf7ce1ec8ec29a694596410d0d", epstein_exposed: "sha256:7354f18a7c231d412c39736293291615bb5399426267a1906b916799884490db"}, key_hash: "sha256:d92ce1ffe0666b31f103f36282add74e989880ab31ee0a5c9dd8c534802615e3", last_seen: "2026-12-09"}

	"sha256:d93f2c0c0247c2486a82555302b1915992d21e74c1839dbe8259357ecafacfca": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:027774c9f88aa2b9bbe6b487c71cb5f50e1499efa86b5f22b695bb4a3a8287cf", epstein_exposed: "sha256:61be771689064d00e5e2cb2ebbf6c9e1b871ddbb6c1c97e68a0df3edf153d347"}, key_hash: "sha256:d93f2c0c0247c2486a82555302b1915992d21e74c1839dbe8259357ecafacfca", last_seen: "2026-12-09"}

	"sha256:d9405cb7e49ead11af3280663a251ab36475e043e6c841765ff3434ac82f47ba": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ce4165a837ef7f59ea8947b3c79553ef33506e51685d4301d65c278ac1326c40"}, key_hash: "sha256:d9405cb7e49ead11af3280663a251ab36475e043e6c841765ff3434ac82f47ba", last_seen: "2026-12-09"}

	"sha256:da1cf51caca0608b0046b19801dafcc90ac5fc697293c3fe48f794c93b5b8631": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8f8bcbe49e8c5e69293800ba02dca45e1438989ba256a4d060410f5c0136c82c", epstein_exposed: "sha256:b06deb0c11eed2e71d617229c9937fd06f58e6caa40d0949ebf29901eec2194e"}, key_hash: "sha256:da1cf51caca0608b0046b19801dafcc90ac5fc697293c3fe48f794c93b5b8631", last_seen: "2026-12-09"}

	"sha256:da4005366bd03d25a6debcaa1e8cd793d9b3fe60192ece9a417dcf210f8aac1e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e117bd17617d9fbf44cd84728c26edad53eadfbccc643dc62f2cef3c625a502d"}, key_hash: "sha256:da4005366bd03d25a6debcaa1e8cd793d9b3fe60192ece9a417dcf210f8aac1e", last_seen: "2026-12-09"}

	"sha256:dab3994be364a384a00c8e7f49ed1e8e896691eedb94b0caf5818c5f234dec0a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5de05555e54b7a90e4aad126829fe6f4f7cb9aa7b0087abfa14aeced17deab54", epstein_exposed: "sha256:adcbec8c7e41e82d92637970858541103b2949e2f019a98a42fd6f5e1542ec2c"}, key_hash: "sha256:dab3994be364a384a00c8e7f49ed1e8e896691eedb94b0caf5818c5f234dec0a", last_seen: "2026-12-09"}

	"sha256:dad2afcb07f48a328f185283d2ff1457cd72ffc49ad8a674a14bb11417849f01": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3f5eac5712f5344ac700658311f399b91a3f67d6d5b7a31154c883a751497f79"}, key_hash: "sha256:dad2afcb07f48a328f185283d2ff1457cd72ffc49ad8a674a14bb11417849f01", last_seen: "2026-12-09"}

	"sha256:db18e36260b050ee2120620bfd6a4e6a355478cb8693c2deaa7109418310b238": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3826daabe70ba6490eb15ce0d81fc64766f46bef5d5a5d643a3cebb4da66d232"}, key_hash: "sha256:db18e36260b050ee2120620bfd6a4e6a355478cb8693c2deaa7109418310b238", last_seen: "2026-12-09"}

	"sha256:db65877ed73e54afc8feb9068a9001a3cbe9515ddf3954ece091e6458cc9a8be": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5bf2da2164105a3055d91917033f9e30c955fac4873ea305d2e53cc9a84a389c", epstein_exposed: "sha256:827678ad1177a656478fe637e61bd4c17c693fbadda11a40082acb9ba1c7295e"}, key_hash: "sha256:db65877ed73e54afc8feb9068a9001a3cbe9515ddf3954ece091e6458cc9a8be", last_seen: "2026-12-09"}

	"sha256:db7806ab897959886df4e8a8c2be5739be131243b5e72876130c9d00ea1ae7c3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dff8eb0d95f988158e4c5bb94c826b8e3720900d01c1dc2611137c500fbb62d4", epstein_exposed: "sha256:3f93e86d6ca5d7f4df0c40c2c39c6019323a617d4d2963fa2cc27da98049a543"}, key_hash: "sha256:db7806ab897959886df4e8a8c2be5739be131243b5e72876130c9d00ea1ae7c3", last_seen: "2026-12-09"}

	"sha256:db93b9d6eef5c8a65d8e8d048657ac86d5524e7b36512cd9182c27cfe6b3b288": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a091799d9fc65a23bb781a4add00fa6d1fd2ba2a574f16297320d35d518cf238", epstein_exposed: "sha256:6bcec909de4babe4fb51bb11943a6e1a27f803e83e11eefdc6c228b1f6ecc66f"}, key_hash: "sha256:db93b9d6eef5c8a65d8e8d048657ac86d5524e7b36512cd9182c27cfe6b3b288", last_seen: "2026-12-09"}

	"sha256:dba0c1d3a959a8c12ab6aa91b9a2b8d457962d53920bc91ed7a836e87bebe4fc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:07011866efa7b3541c1502a9f4e600bdf01ea4b21eea059370f627c5a6cec50b", epstein_exposed: "sha256:b6bdf5718173ed1e31c85d7419d6a4b226397cbad7be55b37223880515b15da4"}, key_hash: "sha256:dba0c1d3a959a8c12ab6aa91b9a2b8d457962d53920bc91ed7a836e87bebe4fc", last_seen: "2026-12-09"}

	"sha256:dba9b33fae8b531781687c30d96f02f90c3e5426ce1abd879afddcb1f5464148": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ae19830511037e597b31d7d1c544016f3078d2fad9f246e4df305bd7f37256c5", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:1d256e7b9e8daace28e15c54fc6220744483e78bbf55137c81fbdfc4d9e9f053"}, key_hash: "sha256:dba9b33fae8b531781687c30d96f02f90c3e5426ce1abd879afddcb1f5464148", last_seen: "2026-12-09"}

	"sha256:dbaabb03693ad4ae941bdae77abafeba242d47eeea1c95cb631d4d70a61014ed": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:de590b50a352637569f25c23e8789be94ad3e61c5667324ed29151b22ad750f8"}, key_hash: "sha256:dbaabb03693ad4ae941bdae77abafeba242d47eeea1c95cb631d4d70a61014ed", last_seen: "2026-12-09"}

	"sha256:dbcbd0cd75615f5c4f74433a053bbedceb441d7ad3df5f6b8011c7551be50271": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:61f993692f3bdfa4f90792d2bf35a81aa64bd727cb26b9cff6debfb4115e79b3", epstein_exposed: "sha256:076c7cb5f4ddb5a4d3d714445e9bba3c617c14ecadb58cc219488c70f0b386c5"}, key_hash: "sha256:dbcbd0cd75615f5c4f74433a053bbedceb441d7ad3df5f6b8011c7551be50271", last_seen: "2026-12-09"}

	"sha256:dbe5e767cbc47ff1724e7ec27f14b2d1477e06185c82cd347e0c4cdc4338c4e9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c8a33a28dea3dcae0b93b5f10519869a9598dea9176bd5043555bf32d0e8f62f", epstein_exposed: "sha256:d955b30570c245a9cb3e68855ada2e0261ad31951de1a46905a0019d56da4bdc"}, key_hash: "sha256:dbe5e767cbc47ff1724e7ec27f14b2d1477e06185c82cd347e0c4cdc4338c4e9", last_seen: "2026-12-09"}

	"sha256:dc2737036e711ed0df988897af679d11db0a9188a9629cc3117fbba764c5c4ee": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7c373b0ce00b9e4143ee3b22845b427d4749f1a941ac35427d96ab5a79fa6a50", epstein_exposed: "sha256:4ac0463ec38ba815f6ad656698c13382c6bec78eaa11fcf0372729e159f1fe71"}, key_hash: "sha256:dc2737036e711ed0df988897af679d11db0a9188a9629cc3117fbba764c5c4ee", last_seen: "2026-12-09"}

	"sha256:dc6951af68dc186f1cb9e2f662aac50bd78cfa80a5b53ebff49ecdb796830b4c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0a3fdb4d2a4db2798e9fc27ecadfedbac87116a54747eb9082fdec1276330a62", epstein_exposed: "sha256:c3834cd4dc98ff69527a3eb1d63c7bfdc99a34e760c64f8c68e33313be005572"}, key_hash: "sha256:dc6951af68dc186f1cb9e2f662aac50bd78cfa80a5b53ebff49ecdb796830b4c", last_seen: "2026-12-09"}

	"sha256:dc7c075ab955ac5ffe9ffb113e98e4170d4c2baf82a2d555bba3256b5b3092d8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:feabfd1f3201511934ed4540fd9cac737be3853534c11174fc48c14cbc08f6e2", epstein_exposed: "sha256:eac73347ff8f05fcb5cba2eed234624c862f9f1c6e384032f902a68202a9ab34"}, key_hash: "sha256:dc7c075ab955ac5ffe9ffb113e98e4170d4c2baf82a2d555bba3256b5b3092d8", last_seen: "2026-12-09"}

	"sha256:dc8efbc7817dd262bd590fb9d74ba707853b67560854f2f4265a2cce271e5682": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f9c37f988ae6d9bbe116091ff80c85ddb89998eeda42dddaccb4ac1f3a294b65", epstein_exposed: "sha256:48dc230129f4dbbca4a7f59ec74f12276ffb059bfe50d7b658a34fb9dea65538"}, key_hash: "sha256:dc8efbc7817dd262bd590fb9d74ba707853b67560854f2f4265a2cce271e5682", last_seen: "2026-12-09"}

	"sha256:dc96682dc55d320e07ff8bdb98a1e99ac3c01de3ce3321586959d8b23d3371e5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d747a5921fb6be0f2fd78d1179cc3b7ba228a8d4fe461abbb0ac440314a75ebe", epstein_exposed: "sha256:7aaa7668641a52e91d353eedc8f810aa101d3db83c2084d6fa158ac93ee6bda7"}, key_hash: "sha256:dc96682dc55d320e07ff8bdb98a1e99ac3c01de3ce3321586959d8b23d3371e5", last_seen: "2026-12-09"}

	"sha256:dc98c65be21eb13215259ce2ee4f24ed54e858decd0ce8940a1fd5b4529f3c5c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:663ca63aa2267e8bec20186649fa1b9014d21eda0e3ac6a87be28a6c6808aa5b", epstein_exposed: "sha256:00255f7941f8ed72d09dde645cd0d73242db8cc0901e7e6adfcd4b9e52ad0eb6"}, key_hash: "sha256:dc98c65be21eb13215259ce2ee4f24ed54e858decd0ce8940a1fd5b4529f3c5c", last_seen: "2026-12-09"}

	"sha256:dcaf72967a7f9add042e17486253e5cf55229323543cd04c04f7599313441a65": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e0ee2c1e526e59341ab51a871575e6b7190cc94402864d1d7d11ee560b71cc32"}, key_hash: "sha256:dcaf72967a7f9add042e17486253e5cf55229323543cd04c04f7599313441a65", last_seen: "2026-12-09"}

	"sha256:dcd11642980a8e5c67f8f06578db9d1d1973746e235585854a74ea8e0b8334f7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0222efb00104625a3834c6bb4b5646edf217e452f430e9591716bf762a4b5b74", epstein_exposed: "sha256:d14fbf95f92b79540efea7d917c38c773c4d327c55e798c2b84489be2017b67b"}, key_hash: "sha256:dcd11642980a8e5c67f8f06578db9d1d1973746e235585854a74ea8e0b8334f7", last_seen: "2026-12-09"}

	"sha256:dcd519e7c508c989307a0dc33fb0959cb9728b4344fe8272e271dd45dfeded0d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8d293377249ec46ec08138ef110df8a15c42b500e81a410e2c990be9f4d2324a"}, key_hash: "sha256:dcd519e7c508c989307a0dc33fb0959cb9728b4344fe8272e271dd45dfeded0d", last_seen: "2026-12-09"}

	"sha256:dceee2eeb15048ac72897f0647d65952ad2caa6065c1e6f8de89e8b5e07015dd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:88ba375c74d216473b0db6181c60207575128ec911e397fe010f598d0411d637", epstein_exposed: "sha256:3a133d4cffe48ff4cc3f2f2eeda95c8d784d4b3ad552f7649e1643cc2079d0f3"}, key_hash: "sha256:dceee2eeb15048ac72897f0647d65952ad2caa6065c1e6f8de89e8b5e07015dd", last_seen: "2026-12-09"}

	"sha256:dcfb7a60a260fb75b63996b070286626740110c1633f3451293e9a5b260028cd": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:2421032f26e558f2ec193b43dde049ef846eff9cbf2ac8418bf8084a3fa136d7"}, key_hash: "sha256:dcfb7a60a260fb75b63996b070286626740110c1633f3451293e9a5b260028cd", last_seen: "2026-12-09"}

	"sha256:dcfd220f730addbb89b22899e85b2f10da914729c0e98433907b693587d5f56d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:990737d8032aa1e70260763f4644d8285f936c98d06328cab2ac9934619d1b4f", epstein_exposed: "sha256:bad12f020cbe3442a1f8f8792059533e52a573f262cc12710d6add7f94639f6b"}, key_hash: "sha256:dcfd220f730addbb89b22899e85b2f10da914729c0e98433907b693587d5f56d", last_seen: "2026-12-09"}

	"sha256:dd0c95bec535c63f80800e1673026221813ace1a70231bd17b5e02a259a0b071": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:81cf99f9bd873d7669e8bc2ae9954b99a6f831cb986983c94eb264a630a2deb2", epstein_exposed: "sha256:d7c4060986f215b077af746054b04a21b7b89c494c57846ec304d51104426ec5"}, key_hash: "sha256:dd0c95bec535c63f80800e1673026221813ace1a70231bd17b5e02a259a0b071", last_seen: "2026-12-09"}

	"sha256:dd0ed0ae0a6cf29328e4a37a95f6400cd7285b7e6e8b724cbfa8368090ddff22": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:7d73a95e592470762b4afbb89cfe9516d95aad8d6cca3a71dd9d863ca43ff1ae"}, key_hash: "sha256:dd0ed0ae0a6cf29328e4a37a95f6400cd7285b7e6e8b724cbfa8368090ddff22", last_seen: "2026-12-09"}

	"sha256:dd1e4c2cefecedb7076205302c51e6d4bf4b80a2f2db5acc86bd42d3b9b3c782": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e9433635773384c7688d305227c00234c6f6ef57650473bdb1935a5a58038835", epstein_exposed: "sha256:3aabca12822ce8e3ed7549e530f10ba71304bf454c43e057882c8a1ad5f904c5"}, key_hash: "sha256:dd1e4c2cefecedb7076205302c51e6d4bf4b80a2f2db5acc86bd42d3b9b3c782", last_seen: "2026-12-09"}

	"sha256:dd7a832af6ef3b977e04c612affef389d436bffccee3199eaaee233666fd5b1c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2b7950c888655aa0999eb6830756f93ebe9b0af41ca1f605486817005d4dc7c8", epstein_exposed: "sha256:cea5dafdf316ca0aaa62c8487ad97356e6acdccdfa882bc0f4692b30d2040b97"}, key_hash: "sha256:dd7a832af6ef3b977e04c612affef389d436bffccee3199eaaee233666fd5b1c", last_seen: "2026-12-09"}

	"sha256:dd7b414ed0cb1a8a070900add9c5948a22ee6e4630155c00e3d6cc372847f22a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e59ea08d3174fe3c2a2dab7a7e45c9f6164eb45e64ebe673449b5a4c49bd15d0"}, key_hash: "sha256:dd7b414ed0cb1a8a070900add9c5948a22ee6e4630155c00e3d6cc372847f22a", last_seen: "2026-12-09"}

	"sha256:ddc17855cee0319a1291fe1af3b01ee11786ee293f7897b9ab0b09eb298a1eca": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f4b0cb48ba0ef0bfd76a86bda908d8b4a2f92a56ed8ecd04e16a8dd4708c05f3", epstein_exposed: "sha256:836b9600ddf977bb746412540f014a283142dad45625a8ee68c042a12ca47202"}, key_hash: "sha256:ddc17855cee0319a1291fe1af3b01ee11786ee293f7897b9ab0b09eb298a1eca", last_seen: "2026-12-09"}

	"sha256:dddb259afb921941844b939b6edea1014bd726af89abeb7202bee34ec0653fce": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0e03a73d0b0e8ae6d1b66429ef2f98fd6ed849b0158d8425fe117c2859afaa57", epstein_exposed: "sha256:871cc2f8e4ed531ff0e15dabc678d4542fab9e17343a8a976c945d9e168f5036"}, key_hash: "sha256:dddb259afb921941844b939b6edea1014bd726af89abeb7202bee34ec0653fce", last_seen: "2026-12-09"}

	"sha256:ddde95dd32d39a492d4f42c9d0abe0fda1e4ce6279096c6a1c332b7a257179ff": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:714aefcb7696553c5e61e67843b1ec8da4373cfd7b5766362696472c21c2c99e", epstein_exposed: "sha256:fbee92804ef477c4bf51966f744301689dcfa4af5c922e656b145ec73e9b7f97"}, key_hash: "sha256:ddde95dd32d39a492d4f42c9d0abe0fda1e4ce6279096c6a1c332b7a257179ff", last_seen: "2026-12-09"}

	"sha256:ddffb43fdea68ab7868d87b3088fee9b41e9954ef986d7a2904ab54c5a253801": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:dcd9a6e0acfc69c34766b2b852fd048676301ec024a995a69e3065d37ff9a6eb"}, key_hash: "sha256:ddffb43fdea68ab7868d87b3088fee9b41e9954ef986d7a2904ab54c5a253801", last_seen: "2026-12-09"}

	"sha256:de3d2342043e123586513d8842859822de0efe4c4a2b223ea32151188a5c670b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dff8eb0d95f988158e4c5bb94c826b8e3720900d01c1dc2611137c500fbb62d4", "doc:house_oversight": "sha256:2e93823faa8bc28b1901f65d05c3fdfe8308b1bc4d20e4d719488077b93ef861", epstein_exposed: "sha256:4a7b871a32106533cf47e2381d3ae943f3214c27f8433b0b694639b62e15091b"}, key_hash: "sha256:de3d2342043e123586513d8842859822de0efe4c4a2b223ea32151188a5c670b", last_seen: "2026-12-09"}

	"sha256:de3dda733f9a3ed1ce22fbc3484dc2f3e1c4db96c79a5bceb1892a845211880e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0e6954340b0425d3b7cb9ee69c37cef8dca5048984ff975e52b5e2aafff4884c", epstein_exposed: "sha256:f01f16a11095519061fc3ff72c8597bd758369a037ddf70efa8f446820cb56df"}, key_hash: "sha256:de3dda733f9a3ed1ce22fbc3484dc2f3e1c4db96c79a5bceb1892a845211880e", last_seen: "2026-12-09"}

	"sha256:de75deb1cd070b401cb65e7c73dab4b83d9cb8810ce6a5bfb20150ac8144f9e3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:b2fafa33bc1d97f4e73e07174c05b20b35e227c1d22f0c044fdd997fb00072c2"}, key_hash: "sha256:de75deb1cd070b401cb65e7c73dab4b83d9cb8810ce6a5bfb20150ac8144f9e3", last_seen: "2026-12-09"}

	"sha256:dee7562a0772ecb3974474f6b69c57825173fc517ae09fbff0f42ec46210061c": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:dee7562a0772ecb3974474f6b69c57825173fc517ae09fbff0f42ec46210061c", last_seen: "2026-12-09"}

	"sha256:df2940e4bd6355bc35f8d1f4a05653c426cb6b0db674cd8658a147312dd180e8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:92e3a379ca6c81ee292e3511678a057d598145190a0bf50c4c8b5098269a994f", epstein_exposed: "sha256:9605731ef1195a5c37b7582ccbd6f2a2fe85a2c069e89d0e8cb6b32fdd22ad97"}, key_hash: "sha256:df2940e4bd6355bc35f8d1f4a05653c426cb6b0db674cd8658a147312dd180e8", last_seen: "2026-12-09"}

	"sha256:df40631ca568858e3647c1f8c4d7d3f2b6dd1ccc2409a015f95fed9eca96bfb6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:dab61dad67485bd4b509c41f49b8d65ecb788ed68d2cf871a8060ecc7c473b5e", epstein_exposed: "sha256:dd4e2c428837dfe83f05ca58d41814d198d3eee2171841837b8f05d30a5e96a8"}, key_hash: "sha256:df40631ca568858e3647c1f8c4d7d3f2b6dd1ccc2409a015f95fed9eca96bfb6", last_seen: "2026-12-09"}

	"sha256:df5ec3c742627def41fcfe40c65bc0a42f065294693fdf5c07432afd432216d9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:05dced8ac7a3e93efa6fda32887e646f03c416d7edf0aea145e9da0ace1303b3", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:a90cdf034b429cc3bc6bae0f0c88bf78776a24e217daae4a70f85b09cfb3a1eb"}, key_hash: "sha256:df5ec3c742627def41fcfe40c65bc0a42f065294693fdf5c07432afd432216d9", last_seen: "2026-12-09"}

	"sha256:dfc59c4f2a76a899345f81bd2466e1cf58cf461a647e2a462fce5f072bee7c4b": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:dfc59c4f2a76a899345f81bd2466e1cf58cf461a647e2a462fce5f072bee7c4b", last_seen: "2026-12-09"}

	"sha256:e012b36db6f384ba4bbe6d81817c00f93eb62fa21eb7e64c59b357b47974df70": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ed085575d74c5787552240a052a0f37cb4f2f9b168580faff7640a0177966032", epstein_exposed: "sha256:e0cf2b6745eb144e44e53e23a6ff781e1848d9c6e98e70c98840a86d332af192"}, key_hash: "sha256:e012b36db6f384ba4bbe6d81817c00f93eb62fa21eb7e64c59b357b47974df70", last_seen: "2026-12-09"}

	"sha256:e04a7bd1d122d75811fcbfca54caab816766f003564297327d8d832cc9c4d4b7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:92958b1cee388b14bd904c1df04835aa5dafc41566eef3c2d13d75bf8568ec3a", epstein_exposed: "sha256:5ffc276afab0828873ee1aa59e3bba5d49da96153aecab2627f6014ad65fc463"}, key_hash: "sha256:e04a7bd1d122d75811fcbfca54caab816766f003564297327d8d832cc9c4d4b7", last_seen: "2026-12-09"}

	"sha256:e06e77d2d9f30467cb3808804f91172943632bfa0526dccb1d4696b822d8f250": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a3b80b6cfcd66aceb7b6eb14f279d00f5330a51398c89e1ea311a3d50829fb79", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:2438f7dbd017ffadd16a4337b562679f5d763f4971088e15f1a04b988225c36c"}, key_hash: "sha256:e06e77d2d9f30467cb3808804f91172943632bfa0526dccb1d4696b822d8f250", last_seen: "2026-12-09"}

	"sha256:e0a6bb1400e3782ee9d86a35897adbf0fc31f4522790546f0c561fe364ed429e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b43647b95de0a3c2e041d20a575ab8ec0953a2533ee372445c2088cd09b62d6", epstein_exposed: "sha256:302d5977930357b3bb940dfab17fd612f4cc05fc9ff0734c588ee33ee4acf5ca"}, key_hash: "sha256:e0a6bb1400e3782ee9d86a35897adbf0fc31f4522790546f0c561fe364ed429e", last_seen: "2026-12-09"}

	"sha256:e0ab63cab70139e1605a5634617fd7ad7f36d3531457fd3fa23ec0f0c9f1a516": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3de6d4e48737976877445f61437ecdbc4cad0cb8dc1a03b4df4cf9302290ef24", epstein_exposed: "sha256:12cb007c8ee29f3d26b521b954916802cb1d03e7b221f4f34f1fc940e888a522"}, key_hash: "sha256:e0ab63cab70139e1605a5634617fd7ad7f36d3531457fd3fa23ec0f0c9f1a516", last_seen: "2026-12-09"}

	"sha256:e0b52f52f15dde3eb5825518e3bba0d32a63867e83ee5f493fd9ef4e5f2055b5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d4ecc204f4c2ebdac5f8a1941fe7d933dea8a2067ae2b5778bd1b64a2a7153aa"}, key_hash: "sha256:e0b52f52f15dde3eb5825518e3bba0d32a63867e83ee5f493fd9ef4e5f2055b5", last_seen: "2026-12-09"}

	"sha256:e0f814e6575062c0c85ae075e0aa368a37c8de1a6eaeb002cc871989a97f7dcc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:708ac350662b073968d90b15171183e069aeb7e329a244591fd41f6a5d6ac50e", epstein_exposed: "sha256:5fc94e3af5ebdf74b4f69ee0adf1ee23c03345cecd608d4b8637f962d5361491"}, key_hash: "sha256:e0f814e6575062c0c85ae075e0aa368a37c8de1a6eaeb002cc871989a97f7dcc", last_seen: "2026-12-09"}

	"sha256:e11ad0f3693e7a3ec76ba7c7d77a3cecd810db0dea7d452388a7a8242c7ba227": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d7f7f564aa92c85724cff875c1e3a5a2ae4d63b0f5815577f22023a8d4981a5d", epstein_exposed: "sha256:56a6d17b21365f5aebf2ce4a947fc4e1643cddccaa97fb0662eacdaf6b8289fc"}, key_hash: "sha256:e11ad0f3693e7a3ec76ba7c7d77a3cecd810db0dea7d452388a7a8242c7ba227", last_seen: "2026-12-09"}

	"sha256:e12f441351a309197cae1619b0b5c750756f816083599db5715467c5f342d066": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:86a308c130c79a7a3ce8a0de38cb03d8d8fcc7579e466a6d338885f0c86cc723", epstein_exposed: "sha256:5c240a7d4fafa0dc7fe13f8c4b3943a9db57c11e32039b23707b7559b4c81bac"}, key_hash: "sha256:e12f441351a309197cae1619b0b5c750756f816083599db5715467c5f342d066", last_seen: "2026-12-09"}

	"sha256:e157a4c2dd6badf819cfd7d0b99b5ee1214c6dd2ef671fd218b780c8591c2c05": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:71526bd1200fd22ea480f8f47768ff4badcb348bb85e27aa6974fd6c28f5c556"}, key_hash: "sha256:e157a4c2dd6badf819cfd7d0b99b5ee1214c6dd2ef671fd218b780c8591c2c05", last_seen: "2026-12-10"}

	"sha256:e1d82ed8ed64d1a68e962a5aa2386a80b8e66c3708372599f6d9bcbf7ea7e47f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:68a69b6772dab0ae3a5de20387ad50f6b641ae379d161204e845f2a44ce295a5"}, key_hash: "sha256:e1d82ed8ed64d1a68e962a5aa2386a80b8e66c3708372599f6d9bcbf7ea7e47f", last_seen: "2026-12-09"}

	"sha256:e1e5ed3d476c2d03c02c46cc675e5e32cc4fdc9768759800ec08acc1428b8ee9": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e1e5ed3d476c2d03c02c46cc675e5e32cc4fdc9768759800ec08acc1428b8ee9", last_seen: "2026-12-09"}

	"sha256:e215de1e4c5aa5bc5ef3cc728262d36bd6bbb7ec4893cf35bd14ffddcf7eccb0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f662043d5088c0ba951e9c276dfcd8952bf056d0d807a90cf694712a56910110", epstein_exposed: "sha256:5e2ae3e8e8ed398d9a5d0602300df96ef10b42809314345ed0a67edbc0b83b30"}, key_hash: "sha256:e215de1e4c5aa5bc5ef3cc728262d36bd6bbb7ec4893cf35bd14ffddcf7eccb0", last_seen: "2026-12-09"}

	"sha256:e2238ca54270a6167850a1aa1b360fb6e8625b126dc90161f4e403b9685fe3f4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4a3faf36bb55c662923f203f805d141feed764eb710333e0c1008585c59e2948", epstein_exposed: "sha256:1d3d222f768c028bb2f53d226342ba941757f4aec3a33a5eefd35758643459fb"}, key_hash: "sha256:e2238ca54270a6167850a1aa1b360fb6e8625b126dc90161f4e403b9685fe3f4", last_seen: "2026-12-09"}

	"sha256:e227bde18cffd8a5cd187eb84eff6562abc820f29a8d9347ce69892ff6d4a04f": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:ab4f253bd9f30157cdc7c175063dd1fcbde01f72bea797b5b19fc9f472092a20"}, key_hash: "sha256:e227bde18cffd8a5cd187eb84eff6562abc820f29a8d9347ce69892ff6d4a04f", last_seen: "2026-12-09"}

	"sha256:e22c9059fc9e16b77acaf2b8d87a373d6d2b40bcc44a7a9a6495c56e8b464e61": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b934d4508716832ff760938661dd15e6826f79a16f955e08b23eedaa616b6c99"}, key_hash: "sha256:e22c9059fc9e16b77acaf2b8d87a373d6d2b40bcc44a7a9a6495c56e8b464e61", last_seen: "2026-12-09"}

	"sha256:e264a7552748f3129ca43757a63ad0680517959eeb371646fa533b942b8c9d5d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a964c53f3b1fcbd7739cfd3c813976907443e553a07f37d00a45569b0790e6da", epstein_exposed: "sha256:e96c9b4e615e2ee6eaca76f2aa7da7a17a78e959da9c3e4962eac0d414ccd20c"}, key_hash: "sha256:e264a7552748f3129ca43757a63ad0680517959eeb371646fa533b942b8c9d5d", last_seen: "2026-12-09"}

	"sha256:e26e0fc9b1b57aba7bd3f5cab49cc4526c05ed911d30fa0854c34d13767b6788": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2f49446e5de5293ac06262b36d82682231c1d98006848b686c700a36bcc332e2", epstein_exposed: "sha256:defffee2314c0797c7bcd2ad47e8bc5313c78084674a5cf8a252347e413e2473"}, key_hash: "sha256:e26e0fc9b1b57aba7bd3f5cab49cc4526c05ed911d30fa0854c34d13767b6788", last_seen: "2026-12-09"}

	"sha256:e2754a4e18feb8b6a846a5cd50af0b9c193cad7b2c8bafde1cdc821e4790e1e5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8819a67aab462b5ab1ff608e5992c8e49cbd8c17a35624e06e3d4c8666c2069a", epstein_exposed: "sha256:27cc2e39abc884d15b36883083a44ac75466a3f9416b6f6349bdc4969b8f0e4f"}, key_hash: "sha256:e2754a4e18feb8b6a846a5cd50af0b9c193cad7b2c8bafde1cdc821e4790e1e5", last_seen: "2026-12-09"}

	"sha256:e2860f75ba05fb74287bc1e2e7ce79c113142c9cb588fbe3eb41d6677c6534dc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0ca0bde3d55f8b1fb1a5d4aced210a3c34282960e36326a4eb5d8c0a13b92a53", epstein_exposed: "sha256:295142ebe9f3d4fad12516585813781ba2c3018648ca34fc39b6ce5012898971"}, key_hash: "sha256:e2860f75ba05fb74287bc1e2e7ce79c113142c9cb588fbe3eb41d6677c6534dc", last_seen: "2026-12-09"}

	"sha256:e287c7503bcc4fb9574b54ce4bb73c9cdb7dcf94427180dc969a62bcc9ee3284": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c1829ad2cedbe344eb105191263402942411df75a30d2f935af646f981bca8b4", epstein_exposed: "sha256:34ad866efdd0b53f6485338db93686fa800c40fe717d2ceb26fd7ab64d7cb9de"}, key_hash: "sha256:e287c7503bcc4fb9574b54ce4bb73c9cdb7dcf94427180dc969a62bcc9ee3284", last_seen: "2026-12-09"}

	"sha256:e334ce21639348c1a1888b186bdc12451c041e1488f7e54b428a4af5952404c0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:55753ef3ff08dbe330396ebe5584b54beadc6523da4598c63bb2ae6eb19820ad", epstein_exposed: "sha256:b3ed682f83146140fefa18847f212b1715e8f61ab9a0ddd1247b1ba117898c4c"}, key_hash: "sha256:e334ce21639348c1a1888b186bdc12451c041e1488f7e54b428a4af5952404c0", last_seen: "2026-12-09"}

	"sha256:e3422d422ff849a9763275255dd5bdd7375495718fd2b6cff4adb6bfeff08e6f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d3a22ef81f2703fc262a6a710178da071aa7f99315da3e6cb377bda3c6d660d1", epstein_exposed: "sha256:369686d36e19f58a834ff3ef5a36341f098f4c6dee3115ea1ac9350aca5f9421"}, key_hash: "sha256:e3422d422ff849a9763275255dd5bdd7375495718fd2b6cff4adb6bfeff08e6f", last_seen: "2026-12-09"}

	"sha256:e387bbe451637c1c87b39cb1fdeb746640cd6b41a4fea475f7d52e8232aa6db0": {status: "rejected", reason: "spelling variant of marie_villafana", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:a93bd9ae4575a8888f56fad427e97c9a4a68af18c7fef009e5518f061ed35299"}, key_hash: "sha256:e387bbe451637c1c87b39cb1fdeb746640cd6b41a4fea475f7d52e8232aa6db0", possible_duplicate_of: "sha256:6830eb7a0abaa9848d2d15c362901fa85f8cec7750edc8ae4f35122bbceaf00b", last_seen: "2026-12-09"}

	"sha256:e3ae604257d44d4e4dfbfe8e480bbd554a355f28e942242498fee75b3cdbe458": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a76e6799885ae1d8513898f31a8677bdd25318f4366f5bebb56c35603fcd2b18", epstein_exposed: "sha256:359843a62dcd960b51ca11b39b6c74930f398847692fd965750677bcda82ecf0"}, key_hash: "sha256:e3ae604257d44d4e4dfbfe8e480bbd554a355f28e942242498fee75b3cdbe458", last_seen: "2026-12-09"}

	"sha256:e3c1867639df0885a83fbe8afe7ddc995853d5fa3db3c7140d33293b95b15ca9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9c05d9955769f5695a05ac57b7c3b57b4a95ae8c60a808d98313223d1dc58ba1", epstein_exposed: "sha256:c5e864d9b51a57c0186714279ec024a004daa61c564838a11a392c9e77b2f173"}, key_hash: "sha256:e3c1867639df0885a83fbe8afe7ddc995853d5fa3db3c7140d33293b95b15ca9", last_seen: "2026-12-09"}

	"sha256:e3f13362da38d68d14ee8b1b8a8dfc9119f71d12a407c95513a12146ffa17d0d": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e3f13362da38d68d14ee8b1b8a8dfc9119f71d12a407c95513a12146ffa17d0d", last_seen: "2026-12-09"}

	"sha256:e473a46edc39f516597430b0a79d1e4ef5fc60e6f71f35f74794438efcddb935": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d50664045c170fa23314337b73b2d7fce8593b25cef86a82287266f8ed64ebd7"}, key_hash: "sha256:e473a46edc39f516597430b0a79d1e4ef5fc60e6f71f35f74794438efcddb935", last_seen: "2026-12-09"}

	"sha256:e477e5052763afb80ff54d0efb57c70c312eb0e8303d1c8fae44e28593751da5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:81cf99f9bd873d7669e8bc2ae9954b99a6f831cb986983c94eb264a630a2deb2"}, key_hash: "sha256:e477e5052763afb80ff54d0efb57c70c312eb0e8303d1c8fae44e28593751da5", last_seen: "2026-12-09"}

	"sha256:e49565875b7e77aee58ed44533d5a2284d08d6e84e279ca2e9e945f65e597915": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8167677f24a59aad71866694a9bfdb343e5ff073714590e772930d1b6cec4720", epstein_exposed: "sha256:cbcb8e2b112b990316a7870a155e5705df490b13b7b56d1434223092e35902e5"}, key_hash: "sha256:e49565875b7e77aee58ed44533d5a2284d08d6e84e279ca2e9e945f65e597915", last_seen: "2026-12-09"}

	"sha256:e4bcff5c43974241052e25b537f90d9bb26284ff7f8819ae3511e8dc3e910706": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e4bcff5c43974241052e25b537f90d9bb26284ff7f8819ae3511e8dc3e910706", last_seen: "2026-12-09"}

	"sha256:e4d0e7d052b6b08bde233702920570ebea14643ffd040dad3a1ba27efcb75134": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:272ff9de96fc3213565598203c79727a3f5c285af9234c96496aada99d116785", epstein_exposed: "sha256:e7e6dc80cf0d86eb7c2655076087fbc062388e0ea8963185fdb25ce19d5b8bc6"}, key_hash: "sha256:e4d0e7d052b6b08bde233702920570ebea14643ffd040dad3a1ba27efcb75134", last_seen: "2026-12-09"}

	"sha256:e507c19a7023f22675e997a56799a4c04ff8cbf0873ea468fe53f4f9063298ea": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6db6eddc2be717efc998496acb4ed2de9fe0823645714843ccf39cb762700ce8"}, key_hash: "sha256:e507c19a7023f22675e997a56799a4c04ff8cbf0873ea468fe53f4f9063298ea", last_seen: "2026-12-09"}

	"sha256:e50b79233da2ddfb5ea84b6715b555f813c4482c986789f871f7e9ba9d3674d2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7076b70a2be42f4034256764e2396fb9f4e4e0f7137580515beb523d912e0dd4", epstein_exposed: "sha256:923da545d5a00929cc09766832a57f3e128d7c3cde24e1db7d6ec95f0ea8f7b7"}, key_hash: "sha256:e50b79233da2ddfb5ea84b6715b555f813c4482c986789f871f7e9ba9d3674d2", last_seen: "2026-12-09"}

	"sha256:e533b5da542246d52bd598773ff41e728f9f16f060615bfd98664b2c03f88f72": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f66dc4fbb93f616b541c57357261d165dec3c1d80d5e700110536441602505b2", epstein_exposed: "sha256:cea1a80bc030c26081a44e653525f4ff449a7f50f8fdc0e314bc9c05e728e6da"}, key_hash: "sha256:e533b5da542246d52bd598773ff41e728f9f16f060615bfd98664b2c03f88f72", last_seen: "2026-12-09"}

	"sha256:e5affe25d25817def49ab91887f36b7d48435e85d1535a8636422fd5db2dc03b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5315ba63297c68b9a904dc4b91d5fa3e7b1577fd95b3041f94daee42e6d7a2bd", epstein_exposed: "sha256:0bc2381852dabfb1b9136881131c1fd9724e810e7721a7597ec1212a5ab145d5"}, key_hash: "sha256:e5affe25d25817def49ab91887f36b7d48435e85d1535a8636422fd5db2dc03b", last_seen: "2026-12-09"}

	"sha256:e5b25c7cd771096160d58810f2013fdb0d5d93655b2ceaa07d06e582472664fe": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f9a882c5462f4c20e0aef3051aac240b3ee60d09a883021ec6d42adde68051f9", "doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:73c1889b09b827d79eb1299ec2c1a5ecf031a6779c57d59a9ab26ae7b7a7bc12"}, key_hash: "sha256:e5b25c7cd771096160d58810f2013fdb0d5d93655b2ceaa07d06e582472664fe", last_seen: "2026-12-09"}

	"sha256:e5b80975b0d2758675e929cfc1a23c9ae1d82c8798822dbcc17e240cf321b2c0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8b08f0c738cac1af91a29e5df4789438c89343e91eb1e78a3724bf52f6de3b96", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:1b52df5959cf88c379c8e517a446c1f7fd059af2dbd30e75c5b257fa9c232861"}, key_hash: "sha256:e5b80975b0d2758675e929cfc1a23c9ae1d82c8798822dbcc17e240cf321b2c0", last_seen: "2026-12-09"}

	"sha256:e5e5cf363ecbddc6118a262dfa5d1a200b17420daf206b9afd497b74e25db2b3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c851c105f31d809f6c2d176604e5c4bc363834f27771a59701c5aa99583f6ef5", "doc:house_oversight": "sha256:359d228cbf9a2226fe5213750e06061d8bbff43a01a5721841f10f44b6fc8b77", epstein_exposed: "sha256:5275920c42df73e10b4dd54b4fc82a6d681b3eaff9ee058af0b0f8578ed905bf"}, key_hash: "sha256:e5e5cf363ecbddc6118a262dfa5d1a200b17420daf206b9afd497b74e25db2b3", last_seen: "2026-12-09"}

	"sha256:e5fa7fb4f55723f70e7c4b1d088771da23124b6dfb87f5438054b49c85ffb58e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a4d7717d19fb220642af0e19af089c6885164a8b522373b18ad4b73380abed0f", epstein_exposed: "sha256:547d11ca5554efc96b2a17aab200a74a79fb88c786412b3a7e4d57236b2f79c5"}, key_hash: "sha256:e5fa7fb4f55723f70e7c4b1d088771da23124b6dfb87f5438054b49c85ffb58e", last_seen: "2026-12-09"}

	"sha256:e60aafcacc55fa66003ae186404c27170f08ad06df4bec61195465db6bf6137f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d8270604c741b51ee5923299bb65939e818fc456513e95342596e8bbb4219e46", epstein_exposed: "sha256:87af61895f419fb0a65ab0e84ff12c1124059c761f5afe87bdb68c86e3255fad"}, key_hash: "sha256:e60aafcacc55fa66003ae186404c27170f08ad06df4bec61195465db6bf6137f", last_seen: "2026-12-09"}

	"sha256:e6321ef8d767e8aa98ce8eda0df7b3e39dc0781c57bd5bdce83c87b815ab95b8": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:62dd1ace650e6f36bd7d71da97b56e9924df75a2040f322fc2947c6edd3b9d30", epstein_exposed: "sha256:3bc86765e57d8c036094f8dae4fa2e0b88cd8568804dea85ea7d9c297234d0d0"}, key_hash: "sha256:e6321ef8d767e8aa98ce8eda0df7b3e39dc0781c57bd5bdce83c87b815ab95b8", last_seen: "2026-12-09"}

	"sha256:e63b6b7b466f0aafb235230bd3cd91c568199019ef2c2b80a67a0007b056b60c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3577aaea8828868d0098d809d7d8d4b860633ebe8ac88f03e6d15be0f827e176"}, key_hash: "sha256:e63b6b7b466f0aafb235230bd3cd91c568199019ef2c2b80a67a0007b056b60c", last_seen: "2026-12-09"}

	"sha256:e64c914b6a396e774fecf6a1f421f0603650e5309965ec5db8bc2cb6852f1fe6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aa8a678bc2ac4b2bd6729064bcb9350ee9f0494bd9da1e17542e75363b2fbd9c", epstein_exposed: "sha256:082218db331f1dfd5544ccca7ca506f9e2a60bc5f8c6c94b215fd0bed5901eaf"}, key_hash: "sha256:e64c914b6a396e774fecf6a1f421f0603650e5309965ec5db8bc2cb6852f1fe6", last_seen: "2026-12-09"}

	"sha256:e671b304b5f6f2b2875f08e09f8d01b2d2117d4cf166a3ec83a3f379d1d95de0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59c90b96a3d73f125df00881aa544c1f2c5975e6785eaa1815ba8bee1223ab6e", epstein_exposed: "sha256:c68ad84b2de484e068ac6689dff1f8c5eb2933c893782b7d7fa00d9316672492"}, key_hash: "sha256:e671b304b5f6f2b2875f08e09f8d01b2d2117d4cf166a3ec83a3f379d1d95de0", last_seen: "2026-12-09"}

	"sha256:e6a2820c60fea972438389dd7d729c3cf7612e7ec930079a30d5123bcf294a17": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:59c90b96a3d73f125df00881aa544c1f2c5975e6785eaa1815ba8bee1223ab6e", epstein_exposed: "sha256:b8b7ebf28daed0c1dc13b08f582f4e6214145c265dec37c6aa4abe99f131d653"}, key_hash: "sha256:e6a2820c60fea972438389dd7d729c3cf7612e7ec930079a30d5123bcf294a17", last_seen: "2026-12-09"}

	"sha256:e6b81baf0509518b6386363164cf39741ba5486cd43e99ba52c37f6bfee9b7a9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c9b6a815732bd64be9b19e5dd9f1d927717a0df213402677216fd0d2907ee7ec", epstein_exposed: "sha256:ac482c980a0e580a5cc059cb488ef590172b368f663d69517387c30ef32f9ffd"}, key_hash: "sha256:e6b81baf0509518b6386363164cf39741ba5486cd43e99ba52c37f6bfee9b7a9", last_seen: "2026-12-09"}

	"sha256:e6bbd9d8a36fb82a4a9ff53f5de8b2326ca9777fbd39bdf1814c6fa6afe66b3e": {status: "rejected", reason: "spelling variant of glenn_dubin", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9db69c6f4bf85f235926a91ca3262cff156588279236b00991088e0bfb9fb20f"}, key_hash: "sha256:e6bbd9d8a36fb82a4a9ff53f5de8b2326ca9777fbd39bdf1814c6fa6afe66b3e", possible_duplicate_of: "sha256:84c486b33ec346e0d0deea45170e09cbe9ca6f4198ac6df23cb31e862587151a", last_seen: "2026-12-09"}

	"sha256:e6c2a5c457508ac816cb6c6c6c53c0c28e7374aced0eb34a00293fa4ba2ad998": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ed8c8470b1dd8f5cd7fc67cd7acff29433d2f6c5036105d475a1beda20cb22be", epstein_exposed: "sha256:d296039eebe03170b7c50a3800c31063946adaacac00aafb060eeb49c3e9fa2d"}, key_hash: "sha256:e6c2a5c457508ac816cb6c6c6c53c0c28e7374aced0eb34a00293fa4ba2ad998", last_seen: "2026-12-09"}

	"sha256:e6decdb57e7021c525a7f631f42dcc27efb004c2fc451860da47c826707a377d": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:645aed2ce967a45010bd2e933caa871fdfb8e5910cbdda648330289e88fd7890"}, key_hash: "sha256:e6decdb57e7021c525a7f631f42dcc27efb004c2fc451860da47c826707a377d", last_seen: "2026-12-09"}

	"sha256:e71e31476d074daa35b42d0047c86bb0bf14f7ba2bd278aef4f086deedf2db13": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3deb9c8c2482bb573c632534349e39cb904be1202380c052518f05ab7e594fa6", epstein_exposed: "sha256:212a697cff2f3445315ab8ac5ab4242ce9424ea1f62099b33481ecb5c25ca663"}, key_hash: "sha256:e71e31476d074daa35b42d0047c86bb0bf14f7ba2bd278aef4f086deedf2db13", last_seen: "2026-12-09"}

	"sha256:e755d317eeb6008d2a5c3369fe5ad4e3606005275ccf6ba687d889f0879608df": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7e878b12b707c9c2f4baec0dca2e01281c1f526f66badda7016ee9d61dd0fb6e"}, key_hash: "sha256:e755d317eeb6008d2a5c3369fe5ad4e3606005275ccf6ba687d889f0879608df", last_seen: "2026-12-09"}

	"sha256:e77008fca987fdd32ef9167880927b235a99e5295fa88a5d2a28f110a372cc89": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:538cd1813ed25268dde84a75b2d1e8fc3892abc607a68baf64a6c43f6891921e", epstein_exposed: "sha256:814f42956f08d3eed5d685953a77cc95890b5efaf8a03c3c1c02c6d0dce5d107"}, key_hash: "sha256:e77008fca987fdd32ef9167880927b235a99e5295fa88a5d2a28f110a372cc89", last_seen: "2026-12-09"}

	"sha256:e78d0c1bd9db92bf2f34055e28315aee4c58f55c1bc9bf331acf4c5c2711c720": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ba5960b255c22f52df25ed792b13d302195391575daa97d8b66bb4a9d93bf53b", epstein_exposed: "sha256:f17605f85103b811fff03d8f9ffd10eb68db43929d77d5a44c91768ba494241f"}, key_hash: "sha256:e78d0c1bd9db92bf2f34055e28315aee4c58f55c1bc9bf331acf4c5c2711c720", last_seen: "2026-12-09"}

	"sha256:e7a34636b7e7897ffb0ae9879a80393ef4eefa3387f7ac3647ee7abf46a6a0d6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6f5640e826004c950d86ab578edbafabbe517033f48f115c7532c00241ab0884", epstein_exposed: "sha256:0e1acc65388efbd0092d9db52f748b6dd620046d2d58e3c3022053a0eb66dcfe"}, key_hash: "sha256:e7a34636b7e7897ffb0ae9879a80393ef4eefa3387f7ac3647ee7abf46a6a0d6", last_seen: "2026-12-09"}

	"sha256:e7a839c4eee289b758eeb1f1e24d14da4da210e29c7497fb085f1fe4117163a0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c4e3bf7d550365a583907d31fe76f6abbbcb39320ad94b7b2f36f94984f60da9", epstein_exposed: "sha256:6815bb93254d1a4fa86c2dab1509c103c9815e2e44b9ad149523316358654aa0"}, key_hash: "sha256:e7a839c4eee289b758eeb1f1e24d14da4da210e29c7497fb085f1fe4117163a0", last_seen: "2026-12-09"}

	"sha256:e7a86e9b3585069232f9d5ea146144cc7de6abfcac5575296b95dae23b7169ca": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e4e394ad12c0350d9a80d84c6cbae01d792b2633e556bb016bdec1ba54f058b3", epstein_exposed: "sha256:bee69c45ac9eaa9660a985bb9782b26330e265fbef3145e6bd980b8decb02a53"}, key_hash: "sha256:e7a86e9b3585069232f9d5ea146144cc7de6abfcac5575296b95dae23b7169ca", last_seen: "2026-12-09"}

	"sha256:e7c5dab7fadd0897bd04280f04ea30fa730281b38ba5d26e7a3231de9055ca6f": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e7c5dab7fadd0897bd04280f04ea30fa730281b38ba5d26e7a3231de9055ca6f", last_seen: "2026-12-09"}

	"sha256:e7dbbd25bd3da024d5caf3b4d15106f9913fda9da968b9b1ff72b268a3c566fb": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e7dbbd25bd3da024d5caf3b4d15106f9913fda9da968b9b1ff72b268a3c566fb", last_seen: "2026-12-09"}

	"sha256:e7df4768ce5e2c25f71a50870bc6748b3311b1487201762ef8e92b75f5d7ad1f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:26ded3e2f41271dfc6aa3e39023ca383d37be03b7b94edcaaf6375dde4638c96", "doc:house_oversight": "sha256:509dfea49431eb498aa02bba6dd4fc201222eee3611d96c2983dd026fce2705d"}, key_hash: "sha256:e7df4768ce5e2c25f71a50870bc6748b3311b1487201762ef8e92b75f5d7ad1f", last_seen: "2026-12-09"}

	"sha256:e7e3166777cc73c90f8a183e1476e18689926d4ae0f60db3d1bff3eafd5a6be5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2bb52d41a4c0bb4080f12e4b2215fcd181c1339ead05f9389a1aeceec0c8bf8b", epstein_exposed: "sha256:c40bc5f664ac202c657c9f5d5281bb95cce9e876ea55ed06416ddfed0e5beae5"}, key_hash: "sha256:e7e3166777cc73c90f8a183e1476e18689926d4ae0f60db3d1bff3eafd5a6be5", last_seen: "2026-12-09"}

	"sha256:e7e511c047339c7f04247237b00302603abedf5045b285cf981e40cbb3288531": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:6d077fe2fd7d45934f996e23504f514e766577310b9e54cc890f7e7613706b8a"}, key_hash: "sha256:e7e511c047339c7f04247237b00302603abedf5045b285cf981e40cbb3288531", last_seen: "2026-12-09"}

	"sha256:e80de16cf5de726c674aa83443e399f3a1dab3c201a4857c5cce3d5182adad33": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ebaf6fd50e28c3ddde2122e595e395096e531c191bb6e29055699d95bb118ad4", epstein_exposed: "sha256:0fc3a416e762d9216188ddcc26663e98f7971d7b37a686099abae7780041cdfc"}, key_hash: "sha256:e80de16cf5de726c674aa83443e399f3a1dab3c201a4857c5cce3d5182adad33", last_seen: "2026-12-09"}

	"sha256:e826726ef8b226965aba3a10e1a560583bd4f7f82dff59adc016bc73726c07b6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b69e445e4ddc7f39980ed4d4f22064373d0fccc041f2d475ebb73f4ebfa30df", epstein_exposed: "sha256:1e95ee3dc5f618caa828f6080a25840558e4a6b26cd8d57d564efdccbd833b66"}, key_hash: "sha256:e826726ef8b226965aba3a10e1a560583bd4f7f82dff59adc016bc73726c07b6", last_seen: "2026-12-09"}

	"sha256:e83850fee2f1cda775f55476348e8dfd85a32364051895e4da9de44bb237b32c": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e83850fee2f1cda775f55476348e8dfd85a32364051895e4da9de44bb237b32c", last_seen: "2026-12-09"}

	"sha256:e85cf6d95a03449d651f7df3a5c7d94851f18c91e3505f9896e1894cec44576e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34ec1686234df600fa1d4af687307f7b8ea1a590a7d1b0356c2a7fc8c7f6b3fe", epstein_exposed: "sha256:6868b9d03d43e5bce45923f10843f06cf5710ceac691465f4368ef6fca7450c0"}, key_hash: "sha256:e85cf6d95a03449d651f7df3a5c7d94851f18c91e3505f9896e1894cec44576e", last_seen: "2026-12-09"}

	"sha256:e86cac533a4af01a63a190da4845679b7af3624048d9d7a4ff2a464a900c15d6": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8136ff3dd172fe2488e17a2d825bc24b798db22ab61071bfcd0a061dda80cb22"}, key_hash: "sha256:e86cac533a4af01a63a190da4845679b7af3624048d9d7a4ff2a464a900c15d6", last_seen: "2026-12-09"}

	"sha256:e894896885edd102563d030d5aafe52f919d44fae8a69a9c6035354e09bc7923": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34ec1686234df600fa1d4af687307f7b8ea1a590a7d1b0356c2a7fc8c7f6b3fe", epstein_exposed: "sha256:4c5f757abb9e074e26ed0e44ebd02f1d11ea26488454fbfb87e352850d499063"}, key_hash: "sha256:e894896885edd102563d030d5aafe52f919d44fae8a69a9c6035354e09bc7923", last_seen: "2026-12-09"}

	"sha256:e89b04a950ce3a03ce5c42f30e119a7200aec06f653ee6595b9db63519195cf5": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e89b04a950ce3a03ce5c42f30e119a7200aec06f653ee6595b9db63519195cf5", last_seen: "2026-12-09"}

	"sha256:e8c28a72d99a8b357bf2e68b786032987c99f1a7388115de54b5475f3f489328": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2d45173d35b3c67ba76657d2c918acc3c926d04e47a2f07d2b693680ff09c386", epstein_exposed: "sha256:94cb5eb31b2517d9e0ae902461322ecfac794d30bda7289b78b0de4ba5cfee55"}, key_hash: "sha256:e8c28a72d99a8b357bf2e68b786032987c99f1a7388115de54b5475f3f489328", last_seen: "2026-12-09"}

	"sha256:e906470ca1efebfeea86fe1d20b9ce134403277d08212aa3430d2a16787e5007": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e906470ca1efebfeea86fe1d20b9ce134403277d08212aa3430d2a16787e5007", last_seen: "2026-12-09"}

	"sha256:e931774db17cb5a3bf9768e9c824fffa8e3f9dd876e5d4a467d08cb598febc4b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6a4033d51791db67b87845b78bc850a402e2df235359517e7014a799f5e8fa7b", epstein_exposed: "sha256:94c67875d50c23e1bf7dcc5c9e91a2913f0e32a14fb7cabd9bed68cc2339116e"}, key_hash: "sha256:e931774db17cb5a3bf9768e9c824fffa8e3f9dd876e5d4a467d08cb598febc4b", last_seen: "2026-12-09"}

	"sha256:e96abba1731583e76086b6b194b3ae90ff2365c6dd9a37adac849760311b1c04": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a3a5940fcbb410d580a871b8cb9af7bd9e57a7ab55eb7d9d60c96df2e5c7ad75", epstein_exposed: "sha256:e31d6b9b65666f307651844899328a4c6dd4cfdffecd4479fce66f227b3e2bcd"}, key_hash: "sha256:e96abba1731583e76086b6b194b3ae90ff2365c6dd9a37adac849760311b1c04", last_seen: "2026-12-09"}

	"sha256:e96d25849fe28cc46f5d0ebd7ba1a7deecb59d8ebdc29de7f2c94bc3190eef4e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:31877bcbd0d2488d9625094b0bb4f7c1b9f4ab1ac267bceaed6b36a91513c864", epstein_exposed: "sha256:882954eca7fb19e9eeb9ce102ad23e372b70a8da9a79eca79fa50c4695656051"}, key_hash: "sha256:e96d25849fe28cc46f5d0ebd7ba1a7deecb59d8ebdc29de7f2c94bc3190eef4e", last_seen: "2026-12-09"}

	"sha256:e9921beb18c5efb22fa50e0e18cf484a6c054585a930d55131246e373c8271a7": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:dc72921fca2a12c134e4f54ef5c8457cdeb720bab52a372fbeacc115a95ad07d"}, key_hash: "sha256:e9921beb18c5efb22fa50e0e18cf484a6c054585a930d55131246e373c8271a7", last_seen: "2026-12-09"}

	"sha256:e999412090ebe690af275dbef370834a00fafd7a5a2cbc2806051cc1c42fe8f7": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:e999412090ebe690af275dbef370834a00fafd7a5a2cbc2806051cc1c42fe8f7", last_seen: "2026-12-09"}

	"sha256:e999ba6e9d616556d7d591488478457c321a8ee522afa61c30c447ca2234e098": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d3c3dd08bb171aa919a32ae469cc69cd24da72bed24614e47688aec137d8bb4e", epstein_exposed: "sha256:8bb7622cd65e362505b3f3c33050c75d6885a6784f21724e55d6a338cd3d699e"}, key_hash: "sha256:e999ba6e9d616556d7d591488478457c321a8ee522afa61c30c447ca2234e098", last_seen: "2026-12-09"}

	"sha256:e9aa45ee80c8ea0405faf1069297348b14b8f8f618ef4407ba3c5f9a72fc3df4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:4cd45341d0b193192ebc3a5078aaae7effcc05a1985b5558e8d705baa7b0cd21", epstein_exposed: "sha256:da51efb6d9995ab60cad221d0fc647edfe72583e6e974cbb4de20b2de654dbd4"}, key_hash: "sha256:e9aa45ee80c8ea0405faf1069297348b14b8f8f618ef4407ba3c5f9a72fc3df4", last_seen: "2026-12-09"}

	"sha256:ea00bc908ad4f8c647fed6712a9b26ca87a0c24a6b82824c41ebe414a48efe9b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8ab779e00f270c1ab9c48256bff7cb3b5e8a7369468ba17525421940cf45a3a1"}, key_hash: "sha256:ea00bc908ad4f8c647fed6712a9b26ca87a0c24a6b82824c41ebe414a48efe9b", last_seen: "2026-12-09"}

	"sha256:ea030573888cab36a2803af3474a3d9b7ec3c939765c43741666b83a9f58bedb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:026b3c5cde040201f3b8fb92e7fb8f0b6399c35513e9042b6dc137b45412a416", epstein_exposed: "sha256:c97498ebaa62343fba2f47162697ffd6d01392301681a3742fe1acc7e85a7429"}, key_hash: "sha256:ea030573888cab36a2803af3474a3d9b7ec3c939765c43741666b83a9f58bedb", last_seen: "2026-12-09"}

	"sha256:ea4c854f3d8993ad8a7dce2f68da9c4f7023caf5c55baa154bb1f9d4da1c597c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:630d371c9e60077755490c2a504e28d94561effb8111328a1e89657738760a95", epstein_exposed: "sha256:bed6107f3a87ae6ac959ac12814854ce1482b1cc5b293030526215ded8bb811d"}, key_hash: "sha256:ea4c854f3d8993ad8a7dce2f68da9c4f7023caf5c55baa154bb1f9d4da1c597c", last_seen: "2026-12-09"}

	"sha256:ea680017da56e8e3a657f51667d816c98282500f8a4149c889f5861a157149b4": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c83f763f1c2f09b30b975bf9a98586630a939850a946f79999008b4d0764c024"}, key_hash: "sha256:ea680017da56e8e3a657f51667d816c98282500f8a4149c889f5861a157149b4", last_seen: "2026-12-09"}

	"sha256:ea72133440d2b412299f15183f7bea336c6820767b02d53d37ac9465d878900e": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:b3e5bc2b64bfac7dae323b30ae0efe1cc320a0bf89d63229fd309d11b417e669"}, key_hash: "sha256:ea72133440d2b412299f15183f7bea336c6820767b02d53d37ac9465d878900e", last_seen: "2026-12-09"}

	"sha256:ead3217423c230da0d934cfb4a2b7ac9b80d457478d46a2ea1540c33065ff651": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:3c2ea06010d51177081a2d58037da001202b7b27d65c5c95d22a44ca07774a8e"}, key_hash: "sha256:ead3217423c230da0d934cfb4a2b7ac9b80d457478d46a2ea1540c33065ff651", last_seen: "2026-12-09"}

	"sha256:eae8ca1ca3835858043d0236819b8a76d391731e5db35c3a5ab009a6c66d3ca2": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:82901f26b883aade9cf52cd880bce8ef79218e94c248f58338617cf2706a9d75", epstein_exposed: "sha256:ffb5d1263bd2a99fece3b352a842664af39d65033e049dfbb21125808b17ec92"}, key_hash: "sha256:eae8ca1ca3835858043d0236819b8a76d391731e5db35c3a5ab009a6c66d3ca2", last_seen: "2026-12-09"}

	"sha256:eb49c0a609cdbe4210875d193ae31758d13457305b1a8e59554e69480248222b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:daab29f727dba269d06fdb973596f87400976984177ecdcd86e6da1ebfe51514", epstein_exposed: "sha256:5432605a91e0f768fa5ee54c19bfac58dce0acdfaac34c97400361e769632d5e"}, key_hash: "sha256:eb49c0a609cdbe4210875d193ae31758d13457305b1a8e59554e69480248222b", last_seen: "2026-12-09"}

	"sha256:eb836078a21d5f561c84c13d24e30c64a585d0b93b8e423f88c25b431815ffd3": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:eb836078a21d5f561c84c13d24e30c64a585d0b93b8e423f88c25b431815ffd3", last_seen: "2026-12-09"}

	"sha256:ebc01cfa07fc641caa78e9554f5b3921e5ade2ec1a59d88e45f5de66c417e6ca": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:eff8c8490ad6529e600bfd6367898cf7cd1601a49eefa3cdcd59d9a3843a230a"}, key_hash: "sha256:ebc01cfa07fc641caa78e9554f5b3921e5ade2ec1a59d88e45f5de66c417e6ca", last_seen: "2026-12-09"}

	"sha256:ebef79b7d0b4aea0c7a4bc04a0b3eb4736efce13a3def78f023e9efb55b59b5a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:ebef79b7d0b4aea0c7a4bc04a0b3eb4736efce13a3def78f023e9efb55b59b5a", last_seen: "2026-12-09"}

	"sha256:ebf0e42c83b7f142c997ed33214d0df6198d8faaf07f9a0254327563ea7abf2d": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:ebf0e42c83b7f142c997ed33214d0df6198d8faaf07f9a0254327563ea7abf2d", last_seen: "2026-12-09"}

	"sha256:ec046e6a3b3ee582f2cf4a6f3a0a6833ac64a23117ba1e57b9603ae9b202e866": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:50931e2ba7494c7cab097f61debe58684b5e988b79e396ecbc54d8db7ffda5df", epstein_exposed: "sha256:d0504e5eb8595d298d135853f237f3c3f25c580ebe8d08d7a9a9c1707fde9a70"}, key_hash: "sha256:ec046e6a3b3ee582f2cf4a6f3a0a6833ac64a23117ba1e57b9603ae9b202e866", last_seen: "2026-12-09"}

	"sha256:ec3003be929320bc6e70a3ddfe50b50d8add09f01266a238a37fdf648f8ca7b1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5df6cad0ad7eb7014d3fbdf2b1620b68bca1861e05a4f686fafb134a58246528", epstein_exposed: "sha256:4cec8585e6eaf595029cd50b0e522a88b1776742adf4c9eeab46b9e259326bca"}, key_hash: "sha256:ec3003be929320bc6e70a3ddfe50b50d8add09f01266a238a37fdf648f8ca7b1", last_seen: "2026-12-09"}

	"sha256:ecf5463541443b7d2b3604b26b9e872c550e105fa153c089dce2400b36423f02": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aeb0101ba0b54580c0a92a51d0158163642ae6f0fc95a1b33bfb788e06e36ecf", epstein_exposed: "sha256:a1ea105ca119d9db30d471e44d1a43b9cada32be162bc94b4706d8e740ce7557"}, key_hash: "sha256:ecf5463541443b7d2b3604b26b9e872c550e105fa153c089dce2400b36423f02", last_seen: "2026-12-09"}

	"sha256:ed001c6afd23d454123c0703a128f208b90eef4feea0f8fe6e32467112f6980e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:69d0cfff7fa4be8ebb0eb3d8cafdf0149708f27ca7f81c7c76d0e42356b15d56", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:0ff10e9b1ea5512db9126c4ca45a4997c8c46bbdaf4b1edd525d4d157e426e47"}, key_hash: "sha256:ed001c6afd23d454123c0703a128f208b90eef4feea0f8fe6e32467112f6980e", last_seen: "2026-12-09"}

	"sha256:ed032e19e5b43d48e99181c5e3c706c5dcc9fa271fa4fdc8d6233c59f01c21d0": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:ed032e19e5b43d48e99181c5e3c706c5dcc9fa271fa4fdc8d6233c59f01c21d0", last_seen: "2026-12-09"}

	"sha256:eda0159c0ec428f6c82f50b96f82a6fdb6104ac384c22f791764f787e84382b1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b24c87c78cda752df2dec02fa1662b62abdd031f81d550da0968b226c64edc98", epstein_exposed: "sha256:10cc54d8dec9ee913f16eae07c3b7ac1ebd2263f6d37dab0244b78ab1b6511a5"}, key_hash: "sha256:eda0159c0ec428f6c82f50b96f82a6fdb6104ac384c22f791764f787e84382b1", last_seen: "2026-12-09"}

	"sha256:edd3f2ffd31b10b9322907e165d62741335908fd64590e353e3dead36a737539": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:8cf7faf428bd7abc1479d002e7506c6a1f22a1ba36673518984d87b01f3b110a"}, key_hash: "sha256:edd3f2ffd31b10b9322907e165d62741335908fd64590e353e3dead36a737539", last_seen: "2026-12-09"}

	"sha256:ee2d46e26b32d6206a754e3d74d84ccd1d9c6e6b9118bb179b99a276d00dba8d": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:ee2d46e26b32d6206a754e3d74d84ccd1d9c6e6b9118bb179b99a276d00dba8d", last_seen: "2026-12-09"}

	"sha256:ee498df0aea9fbd95970c3412c45f494e9f54a59e9644f962e7b153f0991ce1f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:77eeef8d977b160a9a02068538ead884eeca9555ff255f47e6164e27adfdc2e8", epstein_exposed: "sha256:c7b8ff543ccedb5aac7a6aaa34dff53fbbffd5ec5c6fad3bed26bce25c84de21"}, key_hash: "sha256:ee498df0aea9fbd95970c3412c45f494e9f54a59e9644f962e7b153f0991ce1f", last_seen: "2026-12-09"}

	"sha256:ee78eeb32e408a59697b88a697e3d1885af1757a64250c1e46575fdfd5bc234a": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:ee78eeb32e408a59697b88a697e3d1885af1757a64250c1e46575fdfd5bc234a", last_seen: "2026-12-09"}

	"sha256:eeb488d4d02c20024948f793342dd5d3ad4865f935d214bcf1f092e6b446daf1": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:eeb488d4d02c20024948f793342dd5d3ad4865f935d214bcf1f092e6b446daf1", last_seen: "2026-12-09"}

	"sha256:eec197d7ef1184b7f678fa52a3c32b666fcacacda90f1f01d582cc2ddde984a5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:33f85a60fc2471e5f5906c68fdd1ec032da52d018c99409660f217d844e70599", epstein_exposed: "sha256:92e6a0380e7d68a58de14c3dfd1fae4d1eb685b2aff2b9aa9992a79b8133b279"}, key_hash: "sha256:eec197d7ef1184b7f678fa52a3c32b666fcacacda90f1f01d582cc2ddde984a5", last_seen: "2026-12-09"}

	"sha256:eed3890c223a92b502cb80d89314b8f616317f20b3170fa28761aeccb0730e50": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c548ad31f3c189b3a77bc44018a1018ef56f23239abc84e465bb9a8769db2c69", epstein_exposed: "sha256:f11af422c83b7f6caa061ae1fa2302266df3a6688bdc7764689697d9104a460e"}, key_hash: "sha256:eed3890c223a92b502cb80d89314b8f616317f20b3170fa28761aeccb0730e50", last_seen: "2026-12-09"}

	"sha256:eefebaebb9ccc520189c660b6003ae0156e1a2de027f15f8410191a9047a6f6e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:9fdce13acf96afb9038aff4735ef306a2c8c19ec39a5a50c994b25e570110840", epstein_exposed: "sha256:0fd1bb16011ed3785707beb52cca6210c9bdb8ac8f9dce0529102785ac5042bb"}, key_hash: "sha256:eefebaebb9ccc520189c660b6003ae0156e1a2de027f15f8410191a9047a6f6e", last_seen: "2026-12-09"}

	"sha256:ef24efc26ffe523210d641f1f505585b03abdf461527330e419fa7cb45449411": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:506f86ceb4a3c21552d86781a85f37334f426c94215e5731acd9e3e31ff0369a", epstein_exposed: "sha256:93eb10b6e1dd55b91a972c7be7904db1edab06b006ec0bfd75c6dad39c99ab7f"}, key_hash: "sha256:ef24efc26ffe523210d641f1f505585b03abdf461527330e419fa7cb45449411", last_seen: "2026-12-09"}

	"sha256:ef496492da38c4964213a44bfb57defadfec2ea25532c0e0ee9a43c2d4ef16a3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5353cebc4295d6d9b89e9a8dd29b15059f7927a1fff1c9727b401554edb3e60c", epstein_exposed: "sha256:a236e46de604c30df97b27d92dcf1973e5e03bb833eff8665dd4165f13995ccf"}, key_hash: "sha256:ef496492da38c4964213a44bfb57defadfec2ea25532c0e0ee9a43c2d4ef16a3", last_seen: "2026-12-09"}

	"sha256:ef7f7d60461ae6496a1601a2d1c7635b10cd559dc60105ea6f4c0f7b1f8c4ae9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b69e445e4ddc7f39980ed4d4f22064373d0fccc041f2d475ebb73f4ebfa30df", epstein_exposed: "sha256:72a71ae9d3611b62cf9d1f3461ec08979652fd3d80695130c17d48fef4de09e3"}, key_hash: "sha256:ef7f7d60461ae6496a1601a2d1c7635b10cd559dc60105ea6f4c0f7b1f8c4ae9", last_seen: "2026-12-09"}

	"sha256:ef9746cae7d9c7ead2b4d597c21890bd4c69e73e1b02a141b0da6900028e517f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c89703585358cc0b1d67b65d8bff80a6a93d69df6f093a4c1e23437597905a34", epstein_exposed: "sha256:d6b04ed43caa06cb91f90a47eaffa44f4f2c9883525a11653f41a2be54ef1ee3"}, key_hash: "sha256:ef9746cae7d9c7ead2b4d597c21890bd4c69e73e1b02a141b0da6900028e517f", last_seen: "2026-12-09"}

	"sha256:ef98c3f11825f4cfd689691975cb18a48891ddc129b5ce2acae6df0fab903761": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c6e7e66770e8af70b9dcce11b275d21e92764875fdee7114f5990a7231aa5d52", epstein_exposed: "sha256:9ecc9d603792b40fef2cdd798183411a7a1db540e2fb944ef5a4c32c124b8675"}, key_hash: "sha256:ef98c3f11825f4cfd689691975cb18a48891ddc129b5ce2acae6df0fab903761", last_seen: "2026-12-09"}

	"sha256:efaf19b37387f18fb177d2573a12991421efd50e82be4d37508f69c6a4817517": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a576e112b7f7918f31d56de4ef157baff27786d7d624b2723d7e81b0511f55a6", epstein_exposed: "sha256:541eeb3d2926a7700bf76e91bdba19304524faa370b7e52fc282ffd7d4d3b34b"}, key_hash: "sha256:efaf19b37387f18fb177d2573a12991421efd50e82be4d37508f69c6a4817517", last_seen: "2026-12-09"}

	"sha256:f007b0dd34a31975a43415ae551531568455393a7b8f9818e5394935c9c3b370": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c2c9f027e9216ed89b583e35b8997b5703f3ca6d540aae02e6dffd81e1aeb444", "doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:7765780ffe934918e7495764febc1fd0f701cf08d4dc0ce1ea9be145bd084ea6"}, key_hash: "sha256:f007b0dd34a31975a43415ae551531568455393a7b8f9818e5394935c9c3b370", last_seen: "2026-12-09"}

	"sha256:f02b534606f769d9d2a74eab18f541b8eeeeae1ca5b918ba5fc1d89fd1e520a7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7ae427737da8b608c23806eb400782786a1ca2da81b0ea25d150f57bcca6113a", epstein_exposed: "sha256:fb75225479d1c073d7e705f77668f357493c9764d56bc1dd67bc3830388d9b18"}, key_hash: "sha256:f02b534606f769d9d2a74eab18f541b8eeeeae1ca5b918ba5fc1d89fd1e520a7", last_seen: "2026-12-09"}

	"sha256:f05950ede831d96b335d984593932ea832026ce1df439670125f986bfffdebfc": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c0d55aef0133642a61b17bb8cd36e7bbd556804bcb18e2eb99f12a3e14154400", "doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:bbbaffcad7a667747cfd5d8d3d1447b8aa4f120e0dde71bc261405a1a2822c07"}, key_hash: "sha256:f05950ede831d96b335d984593932ea832026ce1df439670125f986bfffdebfc", last_seen: "2026-12-09"}

	"sha256:f05ba5344017bfce0e99daca310273474f7585ab2d56541b75db3d3ea7047616": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:27e6dda94b627e4d08e1d1445f1a2467045a00e0f30256c34e1ffbd5f29a6b5f", epstein_exposed: "sha256:12d983315103b2b5ceaa0e08fab9cbfade267de777ceb1b74298896f7f366ff8"}, key_hash: "sha256:f05ba5344017bfce0e99daca310273474f7585ab2d56541b75db3d3ea7047616", last_seen: "2026-12-09"}

	"sha256:f065b445ec019727f0aa2aebcc8b40eb7f2cc42e6ebaf94eae3dadb54242ad1c": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:a1684d85323dfaecae2e25c803bfcface53a792771f5ca46575fa496703622ff"}, key_hash: "sha256:f065b445ec019727f0aa2aebcc8b40eb7f2cc42e6ebaf94eae3dadb54242ad1c", last_seen: "2026-12-10"}

	"sha256:f09e37594205e4373f9c5d73f60d87421cc9a365075138f782fb575531526324": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d79b399c60662f29322fc205440ad14fff2fc32fad4e55227fff58d1bd1157c3"}, key_hash: "sha256:f09e37594205e4373f9c5d73f60d87421cc9a365075138f782fb575531526324", last_seen: "2026-12-09"}

	"sha256:f116cf11484741d8b026c58cb978aafb036315444bcc2e836f641762d1c7351b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b619aca45a6e50032d8406bc4d20643cb7b64fe864644f1171d5afc0350f87fc", epstein_exposed: "sha256:ec739097c4b8af387d63f3a77d59bccb6fff8f3ad3b9aff57348adc8be05d56d"}, key_hash: "sha256:f116cf11484741d8b026c58cb978aafb036315444bcc2e836f641762d1c7351b", last_seen: "2026-12-09"}

	"sha256:f14234c6394dfa041a087652b6a58539cb3c9a8ada0f746459c296e47c5b299e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:674e45d6b6112d193b5d551ff9f4c4dca67261ca18eec76f81faebfc07ab2437", epstein_exposed: "sha256:f3ad96f7e786eda4a8913225682762e4c1333b403af61e7f5eb048fd9b51092f"}, key_hash: "sha256:f14234c6394dfa041a087652b6a58539cb3c9a8ada0f746459c296e47c5b299e", last_seen: "2026-12-09"}

	"sha256:f1616b884d113a9187b28cf3964da11bb3956b1b7d0c4b88100bff1007571ad7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8c21b992ecd42bb903f1ed543495795c2f104444cc4615255ccfbe88b5945619", epstein_exposed: "sha256:ea92b463abe9e41bd596d892c349eb092cfcf7e964dd963e4189b18c3eef692a"}, key_hash: "sha256:f1616b884d113a9187b28cf3964da11bb3956b1b7d0c4b88100bff1007571ad7", last_seen: "2026-12-09"}

	"sha256:f1f0bbc5a55d70a537a5f45861ca22477c4b75e72d3fafa39dcc59ebc5515460": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:fb9485fa5bc8c6b56037ff41af4aa67b273e90750f2c4a07d6b6a9e025276503"}, key_hash: "sha256:f1f0bbc5a55d70a537a5f45861ca22477c4b75e72d3fafa39dcc59ebc5515460", last_seen: "2026-12-09"}

	"sha256:f1f646fa912df63ccd0c9e09e33841b3117d9e6c4cd329e055d79adf98668f30": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1e80670a781980a0d071292ee9696bc35aafb8b500fbf3fa7b550602ee31c9cd", epstein_exposed: "sha256:4730167bf85b65378f113262596db3265cd7c7c957f17c7c7a2010e3b827c4aa"}, key_hash: "sha256:f1f646fa912df63ccd0c9e09e33841b3117d9e6c4cd329e055d79adf98668f30", last_seen: "2026-12-09"}

	"sha256:f1fec6faaa39d2666a65c189605a5cbc475e2c991d7a478e82faf0f35e3e7bc5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e7b158266e1e8d0ddb1af52f8faac4860e60446c9ce19cb030bf89c7be720338", epstein_exposed: "sha256:7c21daf3d4ac34cae5830b6020573d2c35b149e4fbd36e63bf1f2cb35b493a14"}, key_hash: "sha256:f1fec6faaa39d2666a65c189605a5cbc475e2c991d7a478e82faf0f35e3e7bc5", last_seen: "2026-12-09"}

	"sha256:f25732ffc5c18d58068ed72f3b21944565b01a4b8f75ee7e28e2f6597b91fcc6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:28cb17e84a4507b3a5cfec3317c4b898aaf07d99132db817d6207bf8bef17140", epstein_exposed: "sha256:019f62dad2faa4bed476b2b999407aaef08d776b90a4978c1813f703494fbd19"}, key_hash: "sha256:f25732ffc5c18d58068ed72f3b21944565b01a4b8f75ee7e28e2f6597b91fcc6", last_seen: "2026-12-09"}

	"sha256:f2a6b18f4ec57fa3d1c74a1738e2905233aa3a61b86ea2f94fab780da017a3f9": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:826cb1372d665c0696b42c74eb871976b9ac68d4b399d81af23a60c94f9f2771", epstein_exposed: "sha256:cc77249934eadb7ea846d145759d2caa09f9980822166517780878299aa6d71c"}, key_hash: "sha256:f2a6b18f4ec57fa3d1c74a1738e2905233aa3a61b86ea2f94fab780da017a3f9", last_seen: "2026-12-09"}

	"sha256:f2c2f003117a7145911dd56c0e6d3997b00f4d2723a9249f3332c1ba227d1947": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ba8087c75a2db9ad2c34937f4e690b3db9d41f98a2fe43823c4297edfaa937a0", epstein_exposed: "sha256:66ee59c47e43c3c9ad779ddbc365656aa3f723a39cf9c5a3fb953d38f04da6b0"}, key_hash: "sha256:f2c2f003117a7145911dd56c0e6d3997b00f4d2723a9249f3332c1ba227d1947", last_seen: "2026-12-09"}

	"sha256:f2c5c215d875f2eaba051a81cfe54d16d6e8852d5cbfc08d394dcd96ed99f4b6": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:4944b127a32a512fa4b56c641209e741829c11f981d0f198e0b3765a4db590ed"}, key_hash: "sha256:f2c5c215d875f2eaba051a81cfe54d16d6e8852d5cbfc08d394dcd96ed99f4b6", last_seen: "2026-12-10"}

	"sha256:f2e6932a5805e7379f70c6c3ad4ef43da20762754a3f30ea5ac0f4bf61ba9766": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:b696c6d56c8f7985ba14fe75fb022be0583dc8dc50a699a4ed67a39a6e99fb86", epstein_exposed: "sha256:484eaeced900e49748bcb71f88852e4c8860f3eab566eaf2e7e0868499ed07a1"}, key_hash: "sha256:f2e6932a5805e7379f70c6c3ad4ef43da20762754a3f30ea5ac0f4bf61ba9766", last_seen: "2026-12-09"}

	"sha256:f2e8684888455130ac47d9f00da7abf349ab219a98dcc2bd61253294d0dafe7d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:42897901ab90bdd2c6e46518ea998d2c99341bb37006970ab5d8e328f7f6da56", epstein_exposed: "sha256:8f3c86acee6540e4ad098e6ab734e6c43a365930e266e3178b806f4fba99374a"}, key_hash: "sha256:f2e8684888455130ac47d9f00da7abf349ab219a98dcc2bd61253294d0dafe7d", last_seen: "2026-12-09"}

	"sha256:f2ee068d7d7245518221709ccf768288f6b902100139af76bc50504a918a0aed": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:f2ee068d7d7245518221709ccf768288f6b902100139af76bc50504a918a0aed", last_seen: "2026-12-09"}

	"sha256:f33260f84cc826b5f32d663376f9fc192ed7228a990ac9f57aeccd74fcf88458": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c85d4d365d2606ef780990f2fd6b034d1c9a47919948206ef1cc900ac421f494", epstein_exposed: "sha256:5d8352ae736250de8cc0a774a5c8ea372f14489925e8f3b02b748d1e2ec8f24b"}, key_hash: "sha256:f33260f84cc826b5f32d663376f9fc192ed7228a990ac9f57aeccd74fcf88458", last_seen: "2026-12-09"}

	"sha256:f3336e5a0b06f8f93febb75cb7de46b97bd97fe5ac063d77102b7ff9c76f1328": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:4f5e6541177595ee298daba87e39624bb416510fcb1827e3738b752b55ab4171"}, key_hash: "sha256:f3336e5a0b06f8f93febb75cb7de46b97bd97fe5ac063d77102b7ff9c76f1328", last_seen: "2026-12-09"}

	"sha256:f37e3e709a376e2884ea09c4487add23efa5add99c5ec33b2374177a89d9fd62": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c28782e59f091982bd0e60869dedc7f2b451574053ae5a2fe5be278c7ea9d8de", epstein_exposed: "sha256:8f1aea3ee26df57b5728e166cd0275c9fb526105014559aafe8120ebcc3d7bbf"}, key_hash: "sha256:f37e3e709a376e2884ea09c4487add23efa5add99c5ec33b2374177a89d9fd62", last_seen: "2026-12-09"}

	"sha256:f389d7e714e1b0a73b825e9a17af7ac65febe1a53ea207be87b3e9f1d067776e": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f4d66c8099bf0b04ea00e87aa6f9d303ff1de7ec4e222a36889dcd1bf6d428b0", epstein_exposed: "sha256:2dc9c194c92e72463c1c29b40dcaa5c8787c956d0a6d967114f4e757a35860cd"}, key_hash: "sha256:f389d7e714e1b0a73b825e9a17af7ac65febe1a53ea207be87b3e9f1d067776e", last_seen: "2026-12-09"}

	"sha256:f38a7f395003903eca3fe1eb32931ccab42235ced0e0498c282ed91d0068139c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:eee838283c5f26b1f06adbd6136d43968f40b918ab6a61b65b2115f45d43b3fa", epstein_exposed: "sha256:bcc000c92d154dfb80d46c552497614d04073eae3ab05ed319e082e29fb03afc"}, key_hash: "sha256:f38a7f395003903eca3fe1eb32931ccab42235ced0e0498c282ed91d0068139c", last_seen: "2026-12-09"}

	"sha256:f396aacba8df355faf4a6ad5b38c0e03aee96fc5a72f64ae6462725c8f628a3a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8c967ce1fa7e5df6060831e76251dd8f1158a26a3e534de0f38cf0d75a896176", epstein_exposed: "sha256:f91872706383f0f79eb09e134e4072bf7484a7b6a8912018f1a2372fd9edfe89"}, key_hash: "sha256:f396aacba8df355faf4a6ad5b38c0e03aee96fc5a72f64ae6462725c8f628a3a", last_seen: "2026-12-09"}

	"sha256:f3b9235e467d469d1594c64a6e2c6033def3a2455b57d0765ce58b96e9e7d88d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:27948aa7a59ca3c1f7b09782488d5a61662c2cde728b9e02c819571696b33cc9", "doc:house_oversight": "sha256:e4e9bb29e2a434d5665fa0ab18d10ea6fb8cbd433cbd3dbdac2212e7e8b1b387", epstein_exposed: "sha256:fc0cbe44abef2bf61c5b7471f570b627c9dcc8156e2f1f809fe04a1840f171bb"}, key_hash: "sha256:f3b9235e467d469d1594c64a6e2c6033def3a2455b57d0765ce58b96e9e7d88d", last_seen: "2026-12-09"}

	"sha256:f428b504870d028516d50e133a8437b47f3742a538e1ae8c412996cae59ab01b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:6546006c4f0814275408d12b81ffbc0420d3045aa9a22320d97ec1b52becec57", epstein_exposed: "sha256:0c19857992e232c0a43bf5517f2e4eb7c3860c3230e44724903487536a602c74"}, key_hash: "sha256:f428b504870d028516d50e133a8437b47f3742a538e1ae8c412996cae59ab01b", last_seen: "2026-12-09"}

	"sha256:f460890d03ed8e2d1ecf1aaaf9d71ff3b375d6ccd30a5e3f9ca6074360c2b30f": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2edaf48a5becf97293f0c00493f0e5ffc4730769a28858febc92d3a3078e4626", epstein_exposed: "sha256:4c760a3acb68e26f76b01dc7aab28b0fd000e96f48f3f5c571f5756be2395191"}, key_hash: "sha256:f460890d03ed8e2d1ecf1aaaf9d71ff3b375d6ccd30a5e3f9ca6074360c2b30f", last_seen: "2026-12-09"}

	"sha256:f48020578f4ee6d42877fa9745c0ac21455ffbef5585878594f0e86600bc76d1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f0be6bab962931a340fd00147ca93fb6816b4fc8761e582cb1551d903df5c0d9", epstein_exposed: "sha256:9b95b2b29d2a992d49e70ebeb4d9bc0fc2cb95e2bcd4aa32fa796ac4c1fa9ef5"}, key_hash: "sha256:f48020578f4ee6d42877fa9745c0ac21455ffbef5585878594f0e86600bc76d1", last_seen: "2026-12-09"}

	"sha256:f49e4a019fd74a06fa9896ffa1796275a29955a3ac89295cbf6a882b41af61f3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:5d349667cc698b39ede0da9bd8069e6a43f23c3eba03d5a46bcc54fe58b07f6c"}, key_hash: "sha256:f49e4a019fd74a06fa9896ffa1796275a29955a3ac89295cbf6a882b41af61f3", last_seen: "2026-12-09"}

	"sha256:f4abbfe0c22a15416d7009c37bf43153f150edb14eb3f8d194aeaaeeeef210de": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a0038aa8132835b85ab26be93f7ab754b0b3966aa1c7cb81387bd92eb30c945f", "doc:senate_finance": "sha256:01b72014687c71e8ed4391e9c7e2e599a9ce4cda8c40d2e0b4cd72292c8a7d10", epstein_exposed: "sha256:7c53e6ac3b1ade250a6d63db0ab2a02017b92f559862275b36166c75977e41b3"}, key_hash: "sha256:f4abbfe0c22a15416d7009c37bf43153f150edb14eb3f8d194aeaaeeeef210de", last_seen: "2026-12-09"}

	"sha256:f4bc75e0b21c3f92da7647966cbd2aed6bcd26bfe916eaf6a0994668ef56d900": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5cbcf6507289cf6fed5d79ebaad69956da98fad0cff3880762f419ba9d07057f"}, key_hash: "sha256:f4bc75e0b21c3f92da7647966cbd2aed6bcd26bfe916eaf6a0994668ef56d900", last_seen: "2026-12-09"}

	"sha256:f553ae4680a6064ba944772f921bae23141c33e1fc0dc2bf87b1a6bf98dd8634": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:030dfd736fd20ec26ea36612dbed1663e39265d1146331feb76d9c51fad047ab", epstein_exposed: "sha256:c86da832a53082392d9e20b248bf039a415360622b917f0ee33bba494107ea51"}, key_hash: "sha256:f553ae4680a6064ba944772f921bae23141c33e1fc0dc2bf87b1a6bf98dd8634", last_seen: "2026-12-09"}

	"sha256:f56a1c9e09462f3a15560c82f47afa47b9aa4412d1be9961432d0257138df932": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:933ef48a40904b2b4ffdfbb87aefa8ed60cd07a16cfa95e5902a9622adb8d481", epstein_exposed: "sha256:520639ea3310c4b525bed9532248573982bf365e9cbffb6bda77db5861863e5b"}, key_hash: "sha256:f56a1c9e09462f3a15560c82f47afa47b9aa4412d1be9961432d0257138df932", last_seen: "2026-12-09"}

	"sha256:f56fb38a1d23c027de6cfa48301df990ee4006cbb79d7de863d5e96a1a0f2664": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a6cc5b0976132015f4b73075b38870945f01f1c6a18c590d42cc132bc2da4886", epstein_exposed: "sha256:e24ade3a42720079f1717692d5aca3aee3d781235b7be58acb6f12e56e8a8ad0"}, key_hash: "sha256:f56fb38a1d23c027de6cfa48301df990ee4006cbb79d7de863d5e96a1a0f2664", last_seen: "2026-12-09"}

	"sha256:f5d2fa9c5ae8faa8e48d493503b7af495c84182e3895883f988d683a6806b55c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:ef8d5cfa05c8231d24aaeb67ed517ea1b1ffae7c09c34d9ec1023089a3c38be9"}, key_hash: "sha256:f5d2fa9c5ae8faa8e48d493503b7af495c84182e3895883f988d683a6806b55c", last_seen: "2026-12-09"}

	"sha256:f607bb4c076e03eb4155ce8abfd0a36f7b3ed0713d5e5f25a2f2efec41861fd0": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:fb6c02ac08e5cc7c5cd188bb3286df7abaec5f6398cacd790ee99475c0642b5f"}, key_hash: "sha256:f607bb4c076e03eb4155ce8abfd0a36f7b3ed0713d5e5f25a2f2efec41861fd0", last_seen: "2026-12-09"}

	"sha256:f65b9cde7fcc159234e30677504af3b5d6472178195cc9735c0ad6d97a3d70ba": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:74c99ad9c89f4ddc054afd52b4d4f26ac5bb4a196f872f6b274f128f0443a03c", epstein_exposed: "sha256:c3a8144d866b4ba20fc57f6afb62320c95f59f795e505be5c61eae02d0b21a72"}, key_hash: "sha256:f65b9cde7fcc159234e30677504af3b5d6472178195cc9735c0ad6d97a3d70ba", last_seen: "2026-12-09"}

	"sha256:f68765b497cb8649fa4909930e6389eac53146ea93b0c8ba1face4de6867aeb0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b2eea473849c901c251bc48d6c1cc15ff31e771f92b5e325d35c01d2dde4a05", epstein_exposed: "sha256:97575495424e2429e64850a732a3e1f7b39514b24343d4d3eebd80b0dfc8e502"}, key_hash: "sha256:f68765b497cb8649fa4909930e6389eac53146ea93b0c8ba1face4de6867aeb0", last_seen: "2026-12-09"}

	"sha256:f6c00f46930f07a092f385c768f9ef05737e6d36e2346fadbc4d5412ec588f1b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5f1429bf165e1b2b5dcd40ee05eab8ae01f7a65067072da503804e6a4928de3f"}, key_hash: "sha256:f6c00f46930f07a092f385c768f9ef05737e6d36e2346fadbc4d5412ec588f1b", last_seen: "2026-12-09"}

	"sha256:f6c456a300d90faf88664bb95ac356dfaf90dd8d14bd2404771b31f1237f9fe3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:deb238c2022ec8f1d91f5fc944be5143a6f9ac63db26aad8e695668303d8cad2"}, key_hash: "sha256:f6c456a300d90faf88664bb95ac356dfaf90dd8d14bd2404771b31f1237f9fe3", last_seen: "2026-12-09"}

	"sha256:f6f0b7792f2890666b8f5f1013d062966c3c95602d13dbd433b95ea4f36b7a68": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:71526bd1200fd22ea480f8f47768ff4badcb348bb85e27aa6974fd6c28f5c556"}, key_hash: "sha256:f6f0b7792f2890666b8f5f1013d062966c3c95602d13dbd433b95ea4f36b7a68", last_seen: "2026-12-10"}

	"sha256:f700f629ce1b32c2a1691afd2b268e4e3e240b3f5bbef03077d8f92b440dc092": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7d7837b091f8ed227a5f4b3431f2b4c37281b02d5328e616aa2c41edc588aa01", epstein_exposed: "sha256:a7fcf6976d260cd812ff5146730bb60467984954e5cd65535a894c03c6585bd3"}, key_hash: "sha256:f700f629ce1b32c2a1691afd2b268e4e3e240b3f5bbef03077d8f92b440dc092", last_seen: "2026-12-09"}

	"sha256:f70e47fce68e820a697dd12e8bec863a0814fbe4baa782043f1892c89cb384b4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fdf23ca0f3e16c3636d17badbe8d493801c53de111c117539d05f76ae80b7e8e", epstein_exposed: "sha256:237ae604cc474e3c630006c8ee9a3f3ed86ee976f48adee938e3a3dacb695ff2"}, key_hash: "sha256:f70e47fce68e820a697dd12e8bec863a0814fbe4baa782043f1892c89cb384b4", last_seen: "2026-12-09"}

	"sha256:f72b801dbb272ee7d8e083aa51a0a5cf8bff8b3e8a8191c4088719aaaa1ff1b4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f79a034900715424da7d9a41f9e464fb1585c9249f26a5ce9e41352cdbbeeaa8", epstein_exposed: "sha256:a57e02810e9cedd796fc6407224788e8cc743daf21215cd40f573ac3a54df54e"}, key_hash: "sha256:f72b801dbb272ee7d8e083aa51a0a5cf8bff8b3e8a8191c4088719aaaa1ff1b4", last_seen: "2026-12-09"}

	"sha256:f7862ea11b9441f840071db44c75ab065a14591b65cd87f2fcef6a0a6038bcb1": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34b8e73ff96c9674f972b4097006feb72780f4cf7de34bec7ca6e9d3659c88f4", epstein_exposed: "sha256:aca067371cb244b920aad65b6d3bd170137ce9f6637657f3607843a068051d68"}, key_hash: "sha256:f7862ea11b9441f840071db44c75ab065a14591b65cd87f2fcef6a0a6038bcb1", last_seen: "2026-12-09"}

	"sha256:f7a40c4363df997d8c1193e9ce2a56f5509121933d21228bad7f556ed356cb5b": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:578f358f3990d5f997f57b05b18d9a242136f3a559d3898166a976a849141563", epstein_exposed: "sha256:747b5076fc43f9fc32df645cc3a99b1ff79357d850c7e9440867a82280b80baf"}, key_hash: "sha256:f7a40c4363df997d8c1193e9ce2a56f5509121933d21228bad7f556ed356cb5b", last_seen: "2026-12-09"}

	"sha256:f7e728ea6049d95c78cc7860992cfa23d0ac60bf3931f65a0d4066039946ea63": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:e079dd1aac0125e2b17f34435042ec237bd2cd290248f9e6de414aa75613ff51"}, key_hash: "sha256:f7e728ea6049d95c78cc7860992cfa23d0ac60bf3931f65a0d4066039946ea63", last_seen: "2026-12-09"}

	"sha256:f82e6327a8bf6b821ec0a09f7d59bd0d3a48dde8ba9fbf9172a6b7db23ceb6cb": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09cc310300733a11d008d3fbf30eef7d914790d2668a66f3a7758f18e2333400", epstein_exposed: "sha256:c4eaefa06355fe713881622f941fe6a521f730c2cab0c8ab3be770cc953e9b97"}, key_hash: "sha256:f82e6327a8bf6b821ec0a09f7d59bd0d3a48dde8ba9fbf9172a6b7db23ceb6cb", last_seen: "2026-12-09"}

	"sha256:f8424e82bc589002a6c9bfac9ec8b790c5a90f5c0aae4cb91360eae059222f82": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:34e571301367cf4dd09e341dcec0532a13187ca70920c4c11938e85b96f720c5", epstein_exposed: "sha256:dedfc4d1c12be1074f139f78c724a69992530c4cd266fa26d4c7c77ada70d692"}, key_hash: "sha256:f8424e82bc589002a6c9bfac9ec8b790c5a90f5c0aae4cb91360eae059222f82", last_seen: "2026-12-09"}

	"sha256:f843bad66f6f9e135f0876589b8e47944750f496496f474dcd0694b19995afb9": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:f843bad66f6f9e135f0876589b8e47944750f496496f474dcd0694b19995afb9", last_seen: "2026-12-09"}

	"sha256:f84db813154e3c8ffe60607c0af0f4f86081b62fca34946fea4b3d34026745db": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:a964c53f3b1fcbd7739cfd3c813976907443e553a07f37d00a45569b0790e6da"}, key_hash: "sha256:f84db813154e3c8ffe60607c0af0f4f86081b62fca34946fea4b3d34026745db", last_seen: "2026-12-09"}

	"sha256:f85b47f16b21a4d6e3997cbeac64c690b4ab9f8a2c4f48236c20a8563d1076e7": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ae036005561dde3e088a3adefc6545d6d91423eaa4c6295c48be791441bf8f18", epstein_exposed: "sha256:09c42234ed10accf153e22e4860fe466c91692e6f3af9013126e2bebe3fbfbb2"}, key_hash: "sha256:f85b47f16b21a4d6e3997cbeac64c690b4ab9f8a2c4f48236c20a8563d1076e7", last_seen: "2026-12-09"}

	"sha256:f87b1815b38dde8e4d3a11e5ccd3311ff2519fa999392f94428ee66631bd0a60": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ccbb8325e4aeddbdcbd796ef31a06cccda5dc8c8c57780e11d4396f856dbe2bd", epstein_exposed: "sha256:d5e4beb94a9b9eb9ee0c9237eb5b3e122a9b3dfbc73133b7c4709eace73f001c"}, key_hash: "sha256:f87b1815b38dde8e4d3a11e5ccd3311ff2519fa999392f94428ee66631bd0a60", last_seen: "2026-12-09"}

	"sha256:f87b98b7194cc50972a925bf1a81f47c710ca0da7324a1bd83049f8bf7a93fa5": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:14aac31675bd050b994f96797274fc6f2a04ef2c0e4c241e02950446cbd6d025", "doc:house_oversight": "sha256:d410c0ce74253e718bb6f4a5f50dce1cfc780aaf40cd34af315e791a753808ec", epstein_exposed: "sha256:358c305b98a67e55e0c8917ae2fb2260d69370560bc71344ea371e96722f1f93"}, key_hash: "sha256:f87b98b7194cc50972a925bf1a81f47c710ca0da7324a1bd83049f8bf7a93fa5", last_seen: "2026-12-09"}

	"sha256:f87f4daad9e309df30d62d42d17fd979dad9c563e023922fdf062ae854bec00a": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:486761eb9b56d55cfb178ed309b19475a1fd5c6c04d91bd86c223102640fd3d2", "doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:4255971e231e479cccd338ae54a3b94b3e8c9d58c1b6d9e20244436e29e58d9c"}, key_hash: "sha256:f87f4daad9e309df30d62d42d17fd979dad9c563e023922fdf062ae854bec00a", last_seen: "2026-12-09"}

	"sha256:f89498e6bbaa9d74185f339571d9ce0cfece6e833b6a02b4fe0f886fbc2b07c2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:7575e50c9e6f44da24d749076aee0e04feab2899371d0ec88cbdfdbf2b8b1feb"}, key_hash: "sha256:f89498e6bbaa9d74185f339571d9ce0cfece6e833b6a02b4fe0f886fbc2b07c2", last_seen: "2026-12-09"}

	"sha256:f8aeb540fad2cdeeff2bbb8b7de1f18cd820e9f9803439cc61fab48aff9ca836": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c11f4d8226ee0bb699ac508b0a0367c9979663ec33b83273d0b26e258bfe6830"}, key_hash: "sha256:f8aeb540fad2cdeeff2bbb8b7de1f18cd820e9f9803439cc61fab48aff9ca836", last_seen: "2026-12-09"}

	"sha256:f8cc010d5ec8ae01790cbaaf6534183ce45532cb9c876737184f019eda70f1a4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:1d4b27c4afd8ce1355db1362175193775ff7aead7800e3dbc9f175e0c3cb955f", epstein_exposed: "sha256:16cee20be5078b5df0df9c381a3f64af95036494febde815e3bf25cb22fe065e"}, key_hash: "sha256:f8cc010d5ec8ae01790cbaaf6534183ce45532cb9c876737184f019eda70f1a4", last_seen: "2026-12-09"}

	"sha256:f9023c8b12e80e146afb315df6db0d1a1fa1809d4400873f94118c5394bca672": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:43b3d19704cc3b26555f7a8a0ce767ec21d6d2c80ee368a1b3d601a65ca3e38a"}, key_hash: "sha256:f9023c8b12e80e146afb315df6db0d1a1fa1809d4400873f94118c5394bca672", last_seen: "2026-12-09"}

	"sha256:f9023ccc8647521ae28f7885ec91faa714d71bfef050f9d8e03b4e8de8009026": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:f9023ccc8647521ae28f7885ec91faa714d71bfef050f9d8e03b4e8de8009026", last_seen: "2026-12-09"}

	"sha256:f90ad2debbe5dea08900f84ee3b447f225570964b072b66ab39c457f1debd474": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d9ee408f2d8475b9a680e086e24a7a50559cbeb608d7c62498b13d691250d877", epstein_exposed: "sha256:4347f9222f8164d4379099f66ad11c414187b6fc1d1595f05505c861bf4c2df0"}, key_hash: "sha256:f90ad2debbe5dea08900f84ee3b447f225570964b072b66ab39c457f1debd474", last_seen: "2026-12-09"}

	"sha256:f917fe654422de0186e2a1eb2aeaf549cfd97ea7b86a297b0d59e77caae79cde": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7d85713437a21b31afde8a6e1b4511d7255b5d09d7a033d60b280013bef431c3", "doc:house_oversight": "sha256:7b5a27b6fcc264a73b4f98cae83d9225c14cbe320e6f30303a1f11219baaf701", epstein_exposed: "sha256:82bcb019de37c8eb56cebe4241f915667f171afa16265075bc92c57cb1e3f4d4"}, key_hash: "sha256:f917fe654422de0186e2a1eb2aeaf549cfd97ea7b86a297b0d59e77caae79cde", last_seen: "2026-12-09"}

	"sha256:f94ee229461e63654bc78013080b8e785da836803ea317b45551d650e6ccdc37": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:ae18f4c137675d7ae40d815645e753151a22d46ccfa33f3fb10d30e89d517484"}, key_hash: "sha256:f94ee229461e63654bc78013080b8e785da836803ea317b45551d650e6ccdc37", last_seen: "2026-12-09"}

	"sha256:f9cad68c5fbc0bbbf5888ba5631d30e0bdefefa8a091fbb2bec2270c6acf107c": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:f9cad68c5fbc0bbbf5888ba5631d30e0bdefefa8a091fbb2bec2270c6acf107c", last_seen: "2026-12-09"}

	"sha256:f9f6f3b98693f3133be99780d8bcf8c6b0a7c75f57abb4ddc5a4e8574cbb3547": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8d4b9007e079d0f2abbccdce001e81692052b7ecfc7fcecac2f6bcf01a1a332f"}, key_hash: "sha256:f9f6f3b98693f3133be99780d8bcf8c6b0a7c75f57abb4ddc5a4e8574cbb3547", last_seen: "2026-12-09"}

	"sha256:fa2429fe5d479afda6fb584f5e69f9ff89c5b628955586a5e7617509baf8a7d2": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:09806e22c7f6e6f88c22f0892cbd3c627b46b901e11a8620fa7c237df9276c07"}, key_hash: "sha256:fa2429fe5d479afda6fb584f5e69f9ff89c5b628955586a5e7617509baf8a7d2", last_seen: "2026-12-09"}

	"sha256:fa6e0eb96c8cb9a1a032248d20760c8afa24b0ab58dc932b26a53b2d9e81e32c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:bbd5de9bf3cd9cac7ce7a2666cb24c68e4bcd1a7252aee56aa4d5410e97a96f1", epstein_exposed: "sha256:496de7a64fd1c0c2972edde1f30802e89b77e59e8eb76278ed8d8b0d3558f0d8"}, key_hash: "sha256:fa6e0eb96c8cb9a1a032248d20760c8afa24b0ab58dc932b26a53b2d9e81e32c", last_seen: "2026-12-09"}

	"sha256:fa9cc83d1a59f8ecfcc341b55f00312f33a0b52a36c3a26e8a4793f82c315ac3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fd41dff23944a92305e09bdbd6826c84a89c46457fb6dd0a9b42c43cf94996a7", epstein_exposed: "sha256:7846f1fb153c214e584503a067bb4ee3dc8d62d67ee4e0a10ab0d297c672b63c"}, key_hash: "sha256:fa9cc83d1a59f8ecfcc341b55f00312f33a0b52a36c3a26e8a4793f82c315ac3", last_seen: "2026-12-09"}

	"sha256:faca4e64975f0cb07ce6638e2963b15a6e9941b5016a75148aa31d09cfac6fa0": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7b0b8b86c1561ca4cbc7ee8f1ef637fdf2704a49919aa20f02851efb2590b1b7", epstein_exposed: "sha256:7393b44782c379f3ceb00c825e92122c25b23572dfcb81e7978b35684087ad37"}, key_hash: "sha256:faca4e64975f0cb07ce6638e2963b15a6e9941b5016a75148aa31d09cfac6fa0", last_seen: "2026-12-09"}

	"sha256:faecea1d67a726fcd012e82364e9f5792eb8773a2eadb65f683c8a092f16465b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:81d6d68e25b696d0ec4feeef566347506fe20c69746fffbbfc644844eae0535b"}, key_hash: "sha256:faecea1d67a726fcd012e82364e9f5792eb8773a2eadb65f683c8a092f16465b", last_seen: "2026-12-09"}

	"sha256:fb1432abdb1d927d24dacd3827ef0bf716251c9908d6083633893b8ac3086c69": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:81f3f874a9fda3fdc4c62e13e852d7f89168bfc42b5c63f9afeb6a9563883589", epstein_exposed: "sha256:9dbf995842bab964278ff8fc6302e888c6c9aeb9aa34c0398c869ca5bae79107"}, key_hash: "sha256:fb1432abdb1d927d24dacd3827ef0bf716251c9908d6083633893b8ac3086c69", last_seen: "2026-12-09"}

	"sha256:fb3d0ca570746c91af86ff14e561334f1e54bbcbb493246ee3c58f4fd72c2281": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:cc86fd2b683845eb76425c2271b734b6cc1d3d72ae71389f1792aeb357583a07", epstein_exposed: "sha256:eadf6c76dc5a4e3db8b12243ebf35badee232105fdd220165a5ba3ac3de074a9"}, key_hash: "sha256:fb3d0ca570746c91af86ff14e561334f1e54bbcbb493246ee3c58f4fd72c2281", last_seen: "2026-12-09"}

	"sha256:fb4c3709078851398ed28c3ce5ab212e4ebd83c00fa1612f50461396c150202d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e831865c182bb31c4d82cc3e2ae0915ba806ce0979bea63ffc6bc2e4b92a8126", epstein_exposed: "sha256:6de59b9ec68a3a57a1ffb5121f1b0fec8273641c0f1982b83dde302b8cfdf932"}, key_hash: "sha256:fb4c3709078851398ed28c3ce5ab212e4ebd83c00fa1612f50461396c150202d", last_seen: "2026-12-09"}

	"sha256:fb6f8ed8ea4f4257e27c07133ab71c40d13f6a698e38f1e691968d5fcea4c277": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:f775fe8d0a333e1f462768f64761ca4591485e2ed5628da1f174d6a01fc637c1", epstein_exposed: "sha256:883627631cfdaa570eae32978dec5f3e86795cf0f48b1b834e5fd7cdc4cddee3"}, key_hash: "sha256:fb6f8ed8ea4f4257e27c07133ab71c40d13f6a698e38f1e691968d5fcea4c277", last_seen: "2026-12-09"}

	"sha256:fba9a76c9c5a370c46a85c27463cb3dc668c8782cf9148ea28c1cf182089d053": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3d14e3b8fcce837383b729c80f58e0e55bf85e455a36b67b11152d16157e5d4b", epstein_exposed: "sha256:28b1ecfa7318d2acd5822d34482a98103f1354246a72a265788ceb3890e82707"}, key_hash: "sha256:fba9a76c9c5a370c46a85c27463cb3dc668c8782cf9148ea28c1cf182089d053", last_seen: "2026-12-09"}

	"sha256:fbc5b7d1e6c314fe09dadfb1f9a200b19f9d5ce5d0c01cf5bbadfd2bd63f9f7d": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:aacfb98ea3dab79af44d1135f94d3394a42589ce11e99f8ad5ff38203cf32cf0", epstein_exposed: "sha256:5f66d80e8bf06b284e2fc733b3ba2a2e6dfe0133e0ab023759b66df58de7df4e"}, key_hash: "sha256:fbc5b7d1e6c314fe09dadfb1f9a200b19f9d5ce5d0c01cf5bbadfd2bd63f9f7d", last_seen: "2026-12-09"}

	"sha256:fbccc2e1c11d9c330f1d775492d8ed6680f4cbaf0f79e4d32e85e02c4fae1178": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:e6fb2fb4d3ab5177e823ca4ccd06a611cf1b2de597fcceb915afbf931f068a21", epstein_exposed: "sha256:0ca7f821eab879668043685bd4d8196efa26f8915c9c2e65e4d56a4fc9c65fd6"}, key_hash: "sha256:fbccc2e1c11d9c330f1d775492d8ed6680f4cbaf0f79e4d32e85e02c4fae1178", last_seen: "2026-12-09"}

	"sha256:fbf77425c9eda7c3b68d0339d7b23395e2ff8ba14af73db5faa37b123722caa6": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:5fe8c310a7daa60a2c67e670864fcf7569ac65dd490e4b346ee16817de3a886b"}, key_hash: "sha256:fbf77425c9eda7c3b68d0339d7b23395e2ff8ba14af73db5faa37b123722caa6", last_seen: "2026-12-09"}

	"sha256:fbfa31d32a12f2392943e7c049587fbbfab3d4ae76e9f003c63f306e6692a613": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:cc35ac7e2f137e5cb1bf0b77d5d2a530d16cf34555cb3e3b32c9858096baf9b8", "doc:house_oversight": "sha256:7875839638b6bfa2a291a510aa58a1a57c363e042e6d1fd193ddbb23bbfc30f8", epstein_exposed: "sha256:7f8e87f9af10d48704354220bd7cf7e6562732d50f815b28cc6c091ffd88969e"}, key_hash: "sha256:fbfa31d32a12f2392943e7c049587fbbfab3d4ae76e9f003c63f306e6692a613", last_seen: "2026-12-09"}

	"sha256:fbffc86e8f30484d48e93aa9aaa76cb14783bb899e83664e3e07faa75ddf6da3": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:d2d9c4db54a82ccd02ff9bdf205b158c6e91b623cbec5f2bd58e87bce170ae7f", epstein_exposed: "sha256:0a816ba85976692dda898cd4a275821d757aa1fda98f5c2ef2db86a6ab88921c"}, key_hash: "sha256:fbffc86e8f30484d48e93aa9aaa76cb14783bb899e83664e3e07faa75ddf6da3", last_seen: "2026-12-09"}

	"sha256:fc1811c3c9aaab6774f42462d73f2f382ccfb2a2934b86599ed190f08c1a822c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:167e2e5ef5fd4f7590b2e3e27f63e8554381986eb26898a8a2c30385ae2c45f4"}, key_hash: "sha256:fc1811c3c9aaab6774f42462d73f2f382ccfb2a2934b86599ed190f08c1a822c", last_seen: "2026-12-09"}

	"sha256:fc285486f8b53c8415f83ebe352d55a319c5710b017af2b5c1945a1226f96b54": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:640d5f427126664f2aa7755ac626e48d5dcc2add322ec76abf832f72788f95e9", epstein_exposed: "sha256:83f92e20655366bcf0604fa446cfb2ae2c1f16fb50e253cb12bc79f18ef41256"}, key_hash: "sha256:fc285486f8b53c8415f83ebe352d55a319c5710b017af2b5c1945a1226f96b54", last_seen: "2026-12-09"}

	"sha256:fc3f8c8c34104c944df5c0b9f57c3789811cbf265118b16fefc3f4d09fc5fb96": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:7539eabfa040b2fe2391809c9e0fea3d63436102e6629ea0cb149bf9cd6d7228", epstein_exposed: "sha256:71fe2a69beefd91b3cbd63830002ad598c541f334813137164911964136cd711"}, key_hash: "sha256:fc3f8c8c34104c944df5c0b9f57c3789811cbf265118b16fefc3f4d09fc5fb96", last_seen: "2026-12-09"}

	"sha256:fc646c6d468588b46c8b4df9896f86546ad6d3e4a468be9575b8cacf64285728": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:fc646c6d468588b46c8b4df9896f86546ad6d3e4a468be9575b8cacf64285728", last_seen: "2026-12-09"}

	"sha256:fc6f0ad83b77a168d6b0c3259d3152db4ca83a25ca12c50b029a9b844f9d330c": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f2a738ebf2fda81ff081c144dfebf457f930e07d0910d7ce4b7600d458501587"}, key_hash: "sha256:fc6f0ad83b77a168d6b0c3259d3152db4ca83a25ca12c50b029a9b844f9d330c", last_seen: "2026-12-09"}

	"sha256:fcbc42f92110eed1ec3d69809c664b31d214c7702a282c968b590545e381b61c": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:0f7ec113b7c6c433bf276482509c63a417d0bbcc32c0b255f124f6251eab3f57", epstein_exposed: "sha256:d77ed781e2a24057bd0feb92097cacc932d66b1480b02bc5ad46a53f8e64b4c2"}, key_hash: "sha256:fcbc42f92110eed1ec3d69809c664b31d214c7702a282c968b590545e381b61c", last_seen: "2026-12-09"}

	"sha256:fcbf3448383d6b2fd8c1581a0f83456aab9656d360b91cc9d05d57d7b188cc22": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:8ee9f8f8de4abd4eb8e77cf9b2b8c73791d122bc03bd809f4658859caf0b8508", epstein_exposed: "sha256:f8e013600ac22a19f947f8875c4fcfe5e274b536c5fd5e4b1a4edd05f9ce0482"}, key_hash: "sha256:fcbf3448383d6b2fd8c1581a0f83456aab9656d360b91cc9d05d57d7b188cc22", last_seen: "2026-12-09"}

	"sha256:fd498b5b27e6e57e6f33600964c156b90f08ad7297daaed6fff86310cf57a627": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:39f8b3229a324efd0f324394511dba172df9cf2c1521c1770cbd90b871af860e", epstein_exposed: "sha256:30915fcb45df978a3553d6ef472f9a8c4390d5baec85d3ff2ffe0520c1a5933d"}, key_hash: "sha256:fd498b5b27e6e57e6f33600964c156b90f08ad7297daaed6fff86310cf57a627", last_seen: "2026-12-09"}

	"sha256:fd4b69bacb23540bdde801a2b99d2a3516ec39c812d3106c185909e4d5ccb492": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:f10e9513bf0fe8bd249ad4a01a458b50786e6dec8803f4465285f42fcf972292"}, key_hash: "sha256:fd4b69bacb23540bdde801a2b99d2a3516ec39c812d3106c185909e4d5ccb492", last_seen: "2026-12-09"}

	"sha256:fe07a32552e1634fd82a8a14f872eb408ff9711ced826196dbffca6beacda279": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:09728fc51b66e94a4fdb705741ddc95cd7e36beefa55fdccb048a8c9d646a82b", epstein_exposed: "sha256:0de64956d8994e396f5d3033b3420dec884f693b2ad7deeadb6ea4231af87b06"}, key_hash: "sha256:fe07a32552e1634fd82a8a14f872eb408ff9711ced826196dbffca6beacda279", last_seen: "2026-12-09"}

	"sha256:fe0c6c66f257f3e3f872dc591edecd4ead0f6c6bf5899ddb224e00d99960d7a4": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:19687565fa056df0125b0a460e510af10351b99dd36d04f224803bfa9e28cf69", epstein_exposed: "sha256:7c3c58c4baa88d6499fa39a6ab4f3f2ee318028a512c60d9c219fce2d43fd645"}, key_hash: "sha256:fe0c6c66f257f3e3f872dc591edecd4ead0f6c6bf5899ddb224e00d99960d7a4", last_seen: "2026-12-09"}

	"sha256:fe17f2fa15a7b73fdaea41acc074a48040430697260dbea3bc859d968335a672": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:3cb1fa6e7fab5540378923b714f2378b239a27ce21c14be4c890f997df82af52", epstein_exposed: "sha256:83f8ec1f949642c3bb8da64d302315a5ac53923b606294cf2eeaa0ca55251ac6"}, key_hash: "sha256:fe17f2fa15a7b73fdaea41acc074a48040430697260dbea3bc859d968335a672", last_seen: "2026-12-09"}

	"sha256:fe1c2ad401d2485aa73df4f2271b71c87f96b33a13d2e2a8115f3d4b9a74935a": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:c0216d3bbaa928c140449f94d30d34540e79abc6e7ede43609124d5900e34fd6"}, key_hash: "sha256:fe1c2ad401d2485aa73df4f2271b71c87f96b33a13d2e2a8115f3d4b9a74935a", last_seen: "2026-12-09"}

	"sha256:fe931cf0554c8a8338452344113cfcdb73959690f0f2ab0cc4522ca943ec2456": {status: "pending", nominated_by: "sweep", extractions: {}, key_hash: "sha256:fe931cf0554c8a8338452344113cfcdb73959690f0f2ab0cc4522ca943ec2456", last_seen: "2026-12-09"}

	"sha256:feb4d4077f3bf184b64a296a20685a3d66e14cb4f24f5d3bd0e5db91a79dee63": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:fda7f871d6b1d6d45b939ffa3df0b17a9b6840554a98fbf9dd588dc6c49e4cf6", epstein_exposed: "sha256:1a4b2bd185cbb323771b91aff7d2aee9a180daf42b1826816a603ee24f627494"}, key_hash: "sha256:feb4d4077f3bf184b64a296a20685a3d66e14cb4f24f5d3bd0e5db91a79dee63", last_seen: "2026-12-09"}

	"sha256:fecc250ed1ac1dcb9236334077a2cd1f071b8255e3d0ddf3cdf524a608c54f63": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:2a288f6c88c8d03e87386a1dd6fdf2821fec0ba24cdba0cb9cc8b9afa424c53d", epstein_exposed: "sha256:0ed9b490bd93f21e9bf2aace5f70a997bb1b6b0616d3de5206c6e1fc86a30663"}, key_hash: "sha256:fecc250ed1ac1dcb9236334077a2cd1f071b8255e3d0ddf3cdf524a608c54f63", last_seen: "2026-12-09"}

	"sha256:fef1187325622eabd188c4e43ec48650025ffab4983389091e5b4bb33cea33ae": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:25ed7b2680bb0bca5807a2a174c485e6df6666f37012e5b42d7c43a094f7c915"}, key_hash: "sha256:fef1187325622eabd188c4e43ec48650025ffab4983389091e5b4bb33cea33ae", last_seen: "2026-12-09"}

	"sha256:ff2d308fcebd36b751fad0fafa65568c40e128691a2b4aded8b808227b56e44d": {status: "pending", nominated_by: "sweep", extractions: {"doc:house_oversight": "sha256:fafe520ccc7ab663ca7417b78f4f86b0d7bc1104a60d76d49db7842a41dd73d9", epstein_exposed: "sha256:7b2c396aa1cb055819e43764512b6f39334499156717766b0aa2c8e5a1d7dae8"}, key_hash: "sha256:ff2d308fcebd36b751fad0fafa65568c40e128691a2b4aded8b808227b56e44d", last_seen: "2026-12-09"}

	"sha256:ff3e37c3b62734b0dab8906b23e0e1eae09c1755c758a5e7ba5b6d6f047cb15b": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:5cc6df4fef8fa1eb8b19421ae0d53a8c785d82b54a0ce1372635dfe81ec9ffc6"}, key_hash: "sha256:ff3e37c3b62734b0dab8906b23e0e1eae09c1755c758a5e7ba5b6d6f047cb15b", last_seen: "2026-12-09"}

	"sha256:ff5972b65d81d2e7ccddc051d2f475c3c8e3589fdde19d0c10bbe53029aaa8b5": {status: "pending", nominated_by: "sweep", extractions: {"doc:irs_990": "sha256:45dcd967dcd2dfd599b9db9e3498f056b8f904538ce613153b09d1c08df6e84b"}, key_hash: "sha256:ff5972b65d81d2e7ccddc051d2f475c3c8e3589fdde19d0c10bbe53029aaa8b5", last_seen: "2026-12-10"}

	"sha256:ff69832c4d7052aceff21ba5089ef403109d3e6bcf30e3dcb9471adf64d20b31": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:c05b276843b1d542654a45086905c68757ffa6f92e383f58fbd9aea9d6d439e0", epstein_exposed: "sha256:96f8bd9d1de089316e3ed2f2627fc8804fad2d0299c2ce1318ff0997630b7551"}, key_hash: "sha256:ff69832c4d7052aceff21ba5089ef403109d3e6bcf30e3dcb9471adf64d20b31", last_seen: "2026-12-09"}

	"sha256:ffbea875ad17489370d75187a7125bafe93188372cd56c170e408332aa8dbaef": {status: "pending", nominated_by: "sweep", extractions: {"doc:doj_ocr": "sha256:eb51d0f66ce7b0889b6802245ccb5f6b6ad8c1de022b7e0e7a5af81af8f5dbe7", epstein_exposed: "sha256:a1671e8c39c0b8eabc9e2529ead5ba69ebfeba08e385fc25cf7a1dec3fef1c5d"}, key_hash: "sha256:ffbea875ad17489370d75187a7125bafe93188372cd56c170e408332aa8dbaef", last_seen: "2026-12-09"}

	"sha256:ffe775ee20847dfdb12eed4768b5755f81f7b31648f1dfd7646942882249a7a3": {status: "pending", nominated_by: "sweep", extractions: {epstein_exposed: "sha256:bd62d3989e321637c090bf19788775767a6ee90e0bd96f215b4810222aec0ee9"}, key_hash: "sha256:ffe775ee20847dfdb12eed4768b5755f81f7b31648f1dfd7646942882249a7a3", last_seen: "2026-12-09"}

	sidi_tiemoko_toure: {name: "Sidi Tiémoko Touré", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01762219", epstein_exposed: "sidi-tiemoko-toure"}, doc_count: 8, flight_count: 0, last_seen: "2026-12-09"}

	simon_ghraichy: {name: "Simon Ghraichy", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00284965", epstein_exposed: "simon-ghraichy"}, doc_count: 623, flight_count: 0, last_seen: "2026-12-09"}

	simon_le_bon: {name: "Simon Le Bon", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "simon-le-bon"}, leads: {rhowardstone_v6: "simon-le-bon"}, doc_count: 1, flight_count: 0, last_seen: "2026-12-09"}

	simon_winthrop: {name: "Simon Winthrop", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01820622", epstein_exposed: "simon-winthrop"}, doc_count: 16, flight_count: 0, last_seen: "2026-12-09"}

	sophie_dahl: {name: "Sophie Dahl", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01334074", epstein_exposed: "sophie-dahl"}, leads: {rhowardstone_v6: "sophie-dahl"}, doc_count: 10, flight_count: 0, last_seen: "2026-12-09"}

	stacey_plaskett: {name: "Stacey Plaskett", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00026723", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "stacey-plaskett"}, leads: {rhowardstone_v6: "stacey-plaskett"}, doc_count: 264, flight_count: 0, last_seen: "2026-12-09"}

	steny_hoyer: {name: "Steny Hoyer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "steny-hoyer"}, doc_count: 31, flight_count: 0, last_seen: "2026-12-09"}

	stephanie_seymour: {name: "Stephanie Seymour", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01800372", epstein_exposed: "stephanie-seymour"}, leads: {rhowardstone_v6: "stephanie-seymour"}, doc_count: 51, flight_count: 0, last_seen: "2026-12-09"}

	steve_hanson: {name: "Steve Hanson", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00080871", "doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "steve-hanson"}, leads: {rhowardstone_v6: "steve-hanson"}, doc_count: 9117, flight_count: 0, promoted_as: "steve_hanson", last_seen: "2026-12-09"}

	steven_mnuchin: {name: "Steven Mnuchin", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00021202", epstein_exposed: "steven-mnuchin"}, leads: {rhowardstone_v6: "steven-mnuchin"}, doc_count: 145, flight_count: 0, last_seen: "2026-12-09"}

	steven_spielberg: {name: "Steven Spielberg", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00309049", epstein_exposed: "steven-spielberg"}, leads: {rhowardstone_v6: "steven-spielberg"}, doc_count: 142, flight_count: 0, last_seen: "2026-12-09"}

	stewart_oldfield: {name: "Stewart Oldfield", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-kahn-2026-03-11", "doc:senate_finance": "SFC-wyden-report-2026-08-04", epstein_exposed: "stewart-oldfield"}, doc_count: 28153, flight_count: 0, promoted_as: "stewart_oldfield", last_seen: "2026-12-09"}

	sultan_ahmed_bin_sulayem: {name: "Sultan Ahmed bin Sulayem", status: "promoted", reason: "ticket 18 human review 2026-12-09: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:house_oversight": "HOC-band-2026-06-30", epstein_exposed: "sultan-ahmed-bin-sulayem"}, leads: {rhowardstone_v6: "sultan-ahmed-bin-sulayem"}, doc_count: 6193, flight_count: 0, promoted_as: "sultan_ahmed_bin_sulayem", last_seen: "2026-12-09"}

	susan_rice: {name: "Susan Rice", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA02295628", epstein_exposed: "susan-rice"}, doc_count: 127, flight_count: 0, last_seen: "2026-12-09"}

	tawakol_karman: {name: "Tawakol Karman", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {epstein_exposed: "tawakol-karman"}, doc_count: 6, flight_count: 0, last_seen: "2026-12-09"}

	tazia_smith: {name: "Tazia Smith", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00284910", duggan_usa: "EFTA01344402", epstein_exposed: "tazia-smith"}, leads: {rhowardstone_v6: "tazia-smith"}, doc_count: 12065, flight_count: 0, promoted_as: "tazia_smith", last_seen: "2026-12-09"}

	ted_waitt: {name: "Ted Waitt", status: "pending", nominated_by: "human", extractions: {"doc:doj_ocr": "EFTA00083803", "doc:house_oversight": "HOC-bill-clinton-2026-02-27", epstein_exposed: "ted-waitt"}, doc_count: 385, flight_count: 0, last_seen: "2026-12-09"}

	terje_roed_larsen: {name: "Terje Roed-Larsen", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00020923", "doc:house_oversight": "HOC-gates-2026-06-10", epstein_exposed: "terje-roed-larsen"}, leads: {rhowardstone_v6: "terje-roed-larsen"}, doc_count: 1327, flight_count: 0, last_seen: "2026-12-09"}

	theresa_may: {name: "Theresa May", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00022173", epstein_exposed: "theresa-may"}, doc_count: 58, flight_count: 0, last_seen: "2026-12-09"}

	thomas_massie: {name: "Thomas Massie", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00032518", epstein_exposed: "thomas-massie"}, doc_count: 15, flight_count: 0, last_seen: "2026-12-09"}

	thorbjorn_jagland: {name: "Thorbjorn Jagland", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00020923", "doc:house_oversight": "HOC-gates-2026-06-10", epstein_exposed: "thorbjorn-jagland"}, leads: {rhowardstone_v6: "thorbjorn-jagland"}, doc_count: 796, flight_count: 0, last_seen: "2026-12-09"}

	timothy_geithner: {name: "Timothy Geithner", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01790029", epstein_exposed: "timothy-geithner"}, doc_count: 154, flight_count: 0, last_seen: "2026-12-09"}

	tom_mcmillen: {name: "Tom McMillen", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA01766283", epstein_exposed: "tom-mcmillen"}, leads: {rhowardstone_v6: "tom-mcmillen"}, doc_count: 14, flight_count: 0, last_seen: "2026-12-09"}

	tony_bennett: {name: "Tony Bennett", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {epstein_exposed: "tony-bennett"}, leads: {rhowardstone_v6: "tony-bennett"}, doc_count: 43, flight_count: 0, last_seen: "2026-12-09"}

	tony_randall: {name: "Tony Randall", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01661603", epstein_exposed: "tony-randall"}, leads: {rhowardstone_v6: "tony-randall"}, doc_count: 15, flight_count: 0, last_seen: "2026-12-09"}

	tova_noel: {name: "Tova Noel", status: "pending", nominated_by: "human", extractions: {"doc:doj_ocr": "EFTA00009747", "doc:house_oversight": "HOC-barr-2025-08-18", epstein_exposed: "tova-noel"}, leads: {rhowardstone_v6: "tovah-noel"}, doc_count: 282, flight_count: 0, last_seen: "2026-12-09"}

	tucker_carlson: {name: "Tucker Carlson", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00025392", epstein_exposed: "tucker-carlson"}, leads: {rhowardstone_v6: "tucker-carlson"}, doc_count: 43, flight_count: 0, last_seen: "2026-12-09"}

	vahe_stepanian: {name: "Vahe Stepanian", status: "promoted", reason: "ticket 51 human review 2026-12-10: promoted; documented connection to an existing entity (ADR-004/007)", nominated_by: "sweep", public_basis: "human_verified", extractions: {"doc:doj_ocr": "EFTA00128824", duggan_usa: "EFTA01343972", epstein_exposed: "vahe-stepanian"}, leads: {rhowardstone_v6: "vahe-stepanian"}, doc_count: 17415, flight_count: 0, promoted_as: "vahe_stepanian", last_seen: "2026-12-09"}

	val_kilmer: {name: "Val Kilmer", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00309068", epstein_exposed: "val-kilmer"}, doc_count: 82, flight_count: 0, last_seen: "2026-12-09"}

	valdamier_collens: {name: "Valdamier Collens", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA02639211", epstein_exposed: "valdamier-collens"}, doc_count: 6, flight_count: 0, last_seen: "2026-12-09"}

	vitaly_churkin: {name: "Vitaly Churkin", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:politician", extractions: {"doc:doj_ocr": "EFTA00285053", epstein_exposed: "vitaly-churkin"}, leads: {rhowardstone_v6: "vitaly-churkin"}, doc_count: 148, flight_count: 0, last_seen: "2026-12-09"}

	walter_cronkite: {name: "Walter Cronkite", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA00000525", epstein_exposed: "walter-cronkite"}, leads: {rhowardstone_v6: "walter-cronkite"}, doc_count: 35, flight_count: 1, last_seen: "2026-12-09"}

	xenia_tchoumitcheva: {name: "Xenia Tchoumitcheva", status: "pending", nominated_by: "sweep", public_basis: "epstein_exposed_category:celebrity", extractions: {"doc:doj_ocr": "EFTA01791701", epstein_exposed: "xenia-tchoumitcheva"}, doc_count: 128, flight_count: 0, last_seen: "2026-12-09"}
}
// END GENERATED

// Review queue (ADR-006): pending candidates ranked first by the number of
// strong extractions (any source other than the Epstein Exposed feed and
// doc:doj_ocr, whose full-name hits are weak for common names; ADR-013), then by
// number of extractions (leads not counted), then doc_count, then key for a
// deterministic order; `weak_only` marks candidates with no strong extraction;
// at most 20. Export: cue export . -e candidateQueue
// Hashed records take name and doc_count from the gitignored local file when
// it is present; without it they show only their hash and rank last within
// their extraction count.
_queueCap: 20
_queueSorted: list.Sort([for k, c in candidates if c.status == "pending" {
	let L = _candidatesLocal.hashed[k]
	key: k
	if c.name != _|_ {
		name: c.name
	}
	if c.name == _|_ && L.name != _|_ {
		name: L.name
	}
	nominated_by: c.nominated_by
	extractions:  len(c.extractions)
	strong:       len([for src, _ in c.extractions if src != "epstein_exposed" && src != "doc:doj_ocr" {src}])
	weak_only:    strong == 0
	doc_count: [
		if c.doc_count != _|_ {c.doc_count},
		if L.doc_count != _|_ {L.doc_count},
		0,
	][0]
}], {
	x: _
	y: _
	less: x.strong > y.strong ||
		(x.strong == y.strong && (x.extractions > y.extractions ||
			(x.extractions == y.extractions && (x.doc_count > y.doc_count ||
				(x.doc_count == y.doc_count && x.key < y.key)))))
})
candidateQueue: [for i, c in _queueSorted if i < _queueCap {c}]

// Dedup review (ticket 57): pending candidates whose name fuzzy-matches an
// entity (possible_duplicate_of), sorted by key, uncapped. They rarely rank
// in candidateQueue, so review them from here: same person → add the name as
// an alias of the entity; different person → promote or reject as usual.
// Export: cue export . -e candidateDuplicates (names and entity ids of hashed
// records only with the local file present).
candidateDuplicates: list.Sort([for k, c in candidates if c.status == "pending" && c.possible_duplicate_of != _|_ {
	let L = _candidatesLocal.hashed[k]
	key: k
	if c.name != _|_ {
		name: c.name
	}
	if c.name == _|_ && L.name != _|_ {
		name: L.name
	}
	possible_duplicate_of: [
		if L.possible_duplicate_of != _|_ {L.possible_duplicate_of},
		c.possible_duplicate_of,
	][0]
}], {x: _, y: _, less: x.key < y.key})
