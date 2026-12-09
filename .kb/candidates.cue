// Candidates — names from candidate feeds awaiting review (ADR-004, ADR-006, ADR-009)
//
// Outside the published graph: package kb never imports or is imported by
// package creeps (ADR-003). Nothing here reaches site/data.
//
// Lifecycle: pending → promoted | rejected | excluded. Rejected and excluded
// records stay so the sweep keeps them suppressed; it re-raises one only when
// it gains a new independent extraction or a new document (ADR-006).
//
// extractions vs leads (ADR-009): `extractions` holds sources that count
// toward ADR-004 rule 2 (independent parties, CC BY-compatible or public
// domain). `leads` holds non-commercial sources (rhowardstone v6, OpenSanctions)
// used internally only. Leads are never counted and never published.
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
// ── Protected exclusions (ADR-009) ────────────────────────────────────
// Victims or alleged victims who have not publicly self-identified, and
// minors (excluded_class "victim_not_self_identified" | "minor"), are committed
// only as a salted hash. Such a record has no `name`, no `leads`, no
// `proposed_connection`, no `promoted_as`; its `reason` is the class token;
// its map key and `key` both equal `key_hash`; and its extraction values are
// hashed too (a slug is usually the name in kebab-case).
//
// Hash recipe (all strings UTF-8, digest lowercase hex):
//   key_hash         = "sha256:" + hex(SHA-256(salt + ":" + key))
//   extraction value = "sha256:" + hex(SHA-256(salt + ":" + source + ":" + value))
// where `key` is the normalised key above, `source` is the extraction's map
// key and `value` is the source's raw ID/slug.
//
// The salt (64 lowercase hex chars, from 32 random bytes, e.g.
// `python3 -c 'import secrets; print(secrets.token_hex(32))'`) and the plain
// names live in the gitignored .kb/candidates.local.cue:
//
//   package kb
//   _candidatesLocal: {
//       salt: "<64 hex chars>"
//       protected: {
//           "sha256:<hex>": {name: "<plain name>", key: "<normalised key>"}
//       }
//   }
//
// When that file is present, CUE recomputes every key_hash from salt + key
// and fails vet on a mismatch. Generate the salt once and never rotate it
// without rehashing every protected record: with a lost or changed salt the
// sweep can no longer match protected names, and they come back as pending.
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

#Candidate: {
	key:                  string
	name?:                string
	status:               "pending" | "promoted" | "rejected" | "excluded"
	reason?:              string & !=""
	excluded_class?:      #ExcludedClass
	nominated_by:         "sweep" | "human"
	extractions:          {[string]~(source,_): string}        // source → that source's ID/slug; counts toward ADR-004 rule 2
	leads?:               {[string]~(source,_): string}        // NC sources: internal only, never counted (ADR-009)
	key_hash?:            #KeyHash
	doc_count?:           int & >=0
	flight_count?:        int & >=0
	proposed_connection?: {to: string, document?: string}
	promoted_as?:         string                           // entity id once promoted
	last_seen:            =~"^[0-9]{4}-[0-9]{2}-[0-9]{2}$" // date of last sweep that saw it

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
		key:                  key_hash
		key_hash:             #KeyHash
		reason:               excluded_class
		name?:                _|_
		leads?:               _|_
		proposed_connection?: _|_
		promoted_as?:         _|_
		extractions: [string]: #KeyHash
	}
	if !_protected {
		key:       #CandidateKey
		key_hash?: _|_
	}
}

// Optional local overlay (gitignored .kb/candidates.local.cue). Empty by
// default so vet/export work without it.
_candidatesLocal: {
	salt:      *"" | =~"^[0-9a-f]{64}$"
	protected: {[#KeyHash]~(h,_): {name: string, key: #CandidateKey}}
}

// With the local file present: every local entry must match a committed
// protected record, and its hash must recompute from salt + key.
_candidatesLocalCheck: {
	for h, p in _candidatesLocal.protected {
		"\(h)": candidates[h].key_hash & h &
			("sha256:" + hex.Encode(sha256.Sum256(_candidatesLocal.salt+":"+p.key)))
	}
}

// Existence checks that must not fire on the bare #Candidate definition
// (where every optional field is absent) are applied per record here.
candidates: [string]~(K,_): {
	let C = self
	#Candidate
	key: K
	if !C._protected {
		_namePresent: true & (C.name != _|_)
	}
}
candidates: {
	// ── Human nominations from House Oversight transcripts (ADR-008) ──
	// Extractions left empty: no Exposed slug, rhowardstone slug or Duggan
	// EFTA ID verified yet. The candidate sweep (ticket 17) fills them.
	ted_waitt: {
		name:         "Ted Waitt"
		status:       "pending"
		nominated_by: "human"
		extractions:  {}
		last_seen:    "2026-12-09"
	}
	doug_band: {
		name:         "Doug Band"
		status:       "pending"
		nominated_by: "human"
		extractions:  {}
		last_seen:    "2026-12-09"
	}
	hillary_clinton: {
		name:         "Hillary Clinton"
		status:       "pending"
		nominated_by: "human"
		extractions:  {}
		last_seen:    "2026-12-09"
	}
	tova_noel: {
		name:         "Tova Noel"
		status:       "pending"
		nominated_by: "human"
		extractions:  {}
		last_seen:    "2026-12-09"
	}
}

// Review queue (ADR-006): pending candidates ranked by number of extractions
// (leads not counted), then doc_count, then key for a deterministic order;
// at most 20. Export: cue export . -e candidateQueue
_queueCap: 20
_queueSorted: list.Sort([for k, c in candidates if c.status == "pending" {
	key:          k
	name:         c.name
	nominated_by: c.nominated_by
	extractions:  len(c.extractions)
	doc_count:    *c.doc_count | 0
}], {
	x: _
	y: _
	less: x.extractions > y.extractions ||
		(x.extractions == y.extractions && (x.doc_count > y.doc_count ||
			(x.doc_count == y.doc_count && x.key < y.key)))
})
candidateQueue: [for i, c in _queueSorted if i < _queueCap {c}]
