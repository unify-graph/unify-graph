// HAND-CURATED
// Grand jury transcripts in the DOJ EFTA release (ADR-008, SRC-006).
// Hand-curated; ticket 20 (docs/tasks/data-refresh-2026-12/issues/20-grand-jury-transcript-list.md).
// Ticket 32 adds the DOJ Data Set 6 grand jury exhibits (presentations,
// indictments) as doc_type "grand_jury_exhibit", by the same method.
//
// SRC-006 is not a separate sweep. These are SRC-001 EFTA files tagged
// doc_type "grand_jury_transcript". Each ID was classified from the
// page-1 caption of the DOJ PDF, read from a Wayback Machine copy
// (2026-01..2026-05 snapshots) or, where marked, from Epstein Exposed OCR.
// The DOJ age gate was not bypassed. File boundaries and data-set numbers
// come from the rhowardstone/doj-rescan manifest (2026-09-14); only IDs are
// used (ADR-009). No transcript text is stored, and witness names are left
// out on purpose (grand jury witnesses include victims).
//
// The DOJ "Court Records" folder for In re Grand Jury 05-02 & 07-103
// (EFTA02819479/485/488/502) holds the 2025 unsealing docket, not
// transcripts, so none of those IDs is registered here.
//
// court: "S.D. Fla." (federal grand jury 07-103, West Palm Beach) or
// "S.D.N.Y."; year: year of the grand jury session.
package creeps

documents: {

	// ═══════════════════════════════════════════════════════════
	// S.D. FLA. FEDERAL GRAND JURY 07-103 (WPB), "Operation Leap Year"
	// ═══════════════════════════════════════════════════════════

	"EFTA00009632": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-02-06"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-02-06"
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
	}

	"EFTA00085291": {
		description: "S.D. Fla. federal grand jury 07-103 transcripts, 390-page compilation opening with the 2007-02-06 session"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-02-06"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
		notes:       "Only page 1 checked; later sessions in the bundle not itemised."
	}

	"EFTA00223910": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-02-06; filed as Exhibit 17"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-02-06"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
		notes:       "Classified from Epstein Exposed OCR of page 1 (no Wayback copy fetched)."
	}

	"EFTA00009448": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-02-27"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-02-27"
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
	}

	"EFTA00009478": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, testimony of an FBI special agent, 2007-03-20"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-03-20"
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
	}

	"EFTA00179366": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, testimony of an FBI special agent, 2007-03-20"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-03-20"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
		notes:       "Classified from Epstein Exposed OCR of page 1 (no Wayback copy fetched)."
	}

	"EFTA00223938": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, 2007-03-20; filed as Exhibit 20"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-03-20"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00009502": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, testimony of an FBI special agent, 2007-04-24"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-04-24"
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
	}

	"EFTA00009586": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-04-24; copy produced as US v. Maxwell trial material"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-04-24"
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
	}

	"EFTA00179389": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, testimony of an FBI special agent, 2007-04-24"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-04-24"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
		notes:       "Classified from Epstein Exposed OCR of page 1 (no Wayback copy fetched)."
	}

	"EFTA00223961": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, testimony of an FBI special agent, 2007-04-24; filed as Exhibit 21"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-04-24"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00223971": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-04-24; filed as Exhibit 22"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-04-24"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00009440": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-05-08"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-05-08"
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
	}

	"EFTA00179399": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-05-08"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-05-08"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00224005": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-05-08; filed as Exhibit 24"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-05-08"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00009512": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-05-15"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-05-15"
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
	}

	"EFTA00224040": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, witness testimony (name withheld), 2007-05-15; filed as Exhibit 27"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-05-15"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00224077": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, testimony of an FBI special agent, 2007-05-22; filed as Exhibit 29"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		date:        "2007-05-22"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00179301": {
		description: "S.D. Fla. federal grand jury 07-103 transcript, testimony of an FBI special agent in US v. Epstein et al., 2008-03-18"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2008
		date:        "2008-03-18"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
	}

	"EFTA00009550": {
		description: "Probable S.D. Fla. federal grand jury 07-103 transcript (unconfirmed)"
		doc_type:    "grand_jury_transcript"
		court:       "S.D. Fla."
		year:        2007
		source:      "DOJ EFTA Data Set 7"
		mentions:    {epstein: true}
		notes:       "UNCONFIRMED: no Wayback copy and Epstein Exposed OCR rate-limited. Inferred from its place among DS7's 07-103 transcripts and full-text hits for 'foreperson' and 'duly sworn'. Year assumed."
	}

	// ═══════════════════════════════════════════════════════════
	// S.D.N.Y. 2019 — US v. Epstein (investigation 2018R01618)
	// ═══════════════════════════════════════════════════════════

	"EFTA00008529": {
		description: "S.D.N.Y. grand jury transcript, US v. Epstein, 2019-06-18 session"
		doc_type:    "grand_jury_transcript"
		court:       "S.D.N.Y."
		year:        2019
		date:        "2019-06-18"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {epstein: true}
	}

	"EFTA00008585": {
		description: "S.D.N.Y. grand jury transcript, US v. Epstein, 2019-07-02 session (indictment returned that day)"
		doc_type:    "grand_jury_transcript"
		court:       "S.D.N.Y."
		year:        2019
		date:        "2019-07-02"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {epstein: true}
	}

	// ═══════════════════════════════════════════════════════════
	// S.D.N.Y. 2020-2021 — US v. Maxwell (investigation 2018R01618)
	// ═══════════════════════════════════════════════════════════

	"EFTA00008631": {
		description: "S.D.N.Y. grand jury transcript, US v. Maxwell, 2020-06-29 session (White Plains)"
		doc_type:    "grand_jury_transcript"
		court:       "S.D.N.Y."
		year:        2020
		date:        "2020-06-29"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
	}

	"EFTA00008708": {
		description: "S.D.N.Y. grand jury transcript, US v. Maxwell, 2020-07-08 session (White Plains)"
		doc_type:    "grand_jury_transcript"
		court:       "S.D.N.Y."
		year:        2020
		date:        "2020-07-08"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
	}

	"EFTA00008920": {
		description: "S.D.N.Y. grand jury transcript, US v. Maxwell, 2020-06-29 session; copy stamped as a grand jury exhibit"
		doc_type:    "grand_jury_transcript"
		court:       "S.D.N.Y."
		year:        2020
		date:        "2020-06-29"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
		notes:       "Second copy of the EFTA00008631 session, apparently re-presented to the 2021 superseding grand jury."
	}

	"EFTA00008744": {
		description: "S.D.N.Y. grand jury transcript, US v. Maxwell, 2021-03-29 session (superseding indictment)"
		doc_type:    "grand_jury_transcript"
		court:       "S.D.N.Y."
		year:        2021
		date:        "2021-03-29"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
	}

	// ═══════════════════════════════════════════════════════════
	// S.D.N.Y. GRAND JURY EXHIBITS (DATA SET 6), ticket 32
	// Presentations and indictments put before the grand jury.
	// EFTA00008870 (a DS6 exhibit) stays efta_release in
	// documents_generated.cue and is not repeated here.
	// ═══════════════════════════════════════════════════════════

	"EFTA00008599": {
		description: "S.D.N.Y. grand jury exhibit, US v. Epstein, presentation dated 2019-06-18"
		doc_type:    "grand_jury_exhibit"
		court:       "S.D.N.Y."
		year:        2019
		date:        "2019-06-18"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {epstein: true}
		notes:       "Page 1 reads 'June 18, 2019 Presentation' without 'Grand Jury'. Classed as a grand jury exhibit because it matches the 2019-06-18 session (EFTA00008529) and carries the GM_GLSDNY Bates series of the other DS6 grand jury files."
	}

	"EFTA00008716": {
		description: "S.D.N.Y. grand jury exhibit, US v. Maxwell, grand jury presentation dated 2020-06-29"
		doc_type:    "grand_jury_exhibit"
		court:       "S.D.N.Y."
		year:        2020
		date:        "2020-06-29"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
	}

	"EFTA00008892": {
		description: "S.D.N.Y. grand jury exhibit, US v. Maxwell, grand jury presentation dated 2020-06-29; copy stamped as a grand jury exhibit"
		doc_type:    "grand_jury_exhibit"
		court:       "S.D.N.Y."
		year:        2020
		date:        "2020-06-29"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
		notes:       "Stamped copy of the EFTA00008716 presentation, like the stamped transcript EFTA00008920; which later session it was shown to is not stated on page 1."
	}

	"EFTA00008874": {
		description: "S.D.N.Y. sealed indictment, US v. Maxwell (20 Cr.), returned by the grand jury in 2020"
		doc_type:    "grand_jury_exhibit"
		court:       "S.D.N.Y."
		year:        2020
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
		notes:       "Return date not on pages 1 or 18. The 2020-07-08 transcript (EFTA00008708) refers to the indictment returned 'last week'. Classed as an exhibit because it sits in the DS6 grand jury set; it carries no exhibit stamp."
	}

	"EFTA00008998": {
		description: "S.D.N.Y. superseding indictment S1 20 Cr. 330 (AJN), US v. Maxwell; copy stamped as a grand jury exhibit"
		doc_type:    "grand_jury_exhibit"
		court:       "S.D.N.Y."
		year:        2020
		date:        "2020-07-08"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
		notes:       "UNCONFIRMED date: the 2020-07-08 session (EFTA00008708) presents a proposed superseding indictment correcting two clerical errors, taken to be this S1. The return itself was not checked."
	}

	"EFTA00008863": {
		description: "S.D.N.Y. grand jury exhibit, US v. Maxwell, grand jury presentation dated 2021-03-29"
		doc_type:    "grand_jury_exhibit"
		court:       "S.D.N.Y."
		year:        2021
		date:        "2021-03-29"
		source:      "DOJ EFTA Data Set 6"
		mentions:    {maxwell: true, epstein: true}
	}

	// ═══════════════════════════════════════════════════════════
	// OUTSIDE THE FOUR GRAND JURIES NAMED IN SRC-006
	// ═══════════════════════════════════════════════════════════

	"EFTA00079304": {
		description: "S.D.N.Y. grand jury transcript, US v. Noel and Thomas (MCC guards), 2019-11-14 session"
		doc_type:    "grand_jury_transcript"
		court:       "S.D.N.Y."
		year:        2019
		date:        "2019-11-14"
		source:      "DOJ EFTA Data Set 9"
		mentions:    {epstein: true}
		notes:       "Not one of the four grand juries named in SRC-006 (the MCC guards' case after Epstein's death). Registered because it is a grand jury transcript; a human may drop it."
	}
}
