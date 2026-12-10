// HAND-CURATED
// SRC-016 Senate Finance Committee (Ranking Member Wyden), ADR-006/008. Ticket 24.
// Hand-curated 2026-12-09. Not generated: no sweep script (one report).
//
// The origin (finance.senate.gov) returns 403 to automated clients, so the
// PDF was read from the Internet Archive capture (SRC-021 mirror role,
// ADR-006): `url` is the original, `mirror` the capture. The PDF and its
// extracted text live only in the gitignored .cache/senate-finance/.
// Page references in this file and senate_finance_evidence.cue are the
// printed page numbers, which equal the PDF page index (p.1 = cover).
//
// EFTA stubs: the 30 EFTA IDs the report's footnotes cite; none was
// registered before this ticket. Descriptions give only the citing page and
// footnote and the report's own one-line characterisation; the EFTA PDFs
// themselves were not read. mentions = entities the citing passage ties to
// the document.
package creeps

documents: {
	"SFC-wyden-report-2026-08-04": {
		description: "Senate Finance Committee (Ranking Member Wyden) report: Looking the Other Way: How Wall Street Banks enabled Jeffrey Epstein's sex trafficking (67 pp.)"
		doc_type:    "report"
		source:      "Senate Finance Committee (Ranking Member Ron Wyden)"
		date:        "2026-08-04"
		url:         "https://www.finance.senate.gov/imo/media/doc/wyden_wall_street_epstein_report.pdf"
		mirror: {
			url:      "https://web.archive.org/web/20261028023445/https://www.finance.senate.gov/imo/media/doc/wyden_wall_street_epstein_report.pdf"
			snapshot: "20261028023445"
			sha256:   "18ff5992b5d8dabc02b769df5944641cc287f2220354e8f13834bcf586c8c8e3"
		}
		// Exact name/alias matches (scripts/_match.py normalize) plus three by
		// hand: jp_morgan ("JPMorgan Chase"/"JPMC"), acosta ("Alex Acosta",
		// p.16), trump ("President Trump", p.53).
		mentions: {
			acosta:             true
			apollo:             true
			bank_of_america:    true
			barclays:           true
			bill_gates:         true
			brunel:             true
			butterfly_trust:    true
			darren_indyke:      true
			deutsche_bank:      true
			epstein:            true
			eva_dubin:          true
			financial_trust:    true
			glenn_dubin:        true
			highbridge_capital: true
			jes_staley:         true
			jp_morgan:          true
			leon_black:         true
			maxwell:            true
			mc2_agency:         true
			nadia_marcinkova:   true
			richard_kahn:       true
			southern_trust:     true
			trump:              true
			// Ticket 18: entities promoted 2026-12-09, exact name matches
			eileen_alexanderson: true
			harry_beller:        true
			jamie_dimon:         true
			john_duffy:          true
			mary_erdoes:         true
			paul_morris:         true
			stewart_oldfield:    true
			// Ticket 51: entities promoted 2026-12-10, exact name matches
			debra_black:  true
			paul_barrett: true
		}
	}

	// p.12 fn.21: DOJ records identifying Black's principal banker at Bank of America.
	"EFTA00842296": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA00975612": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA00988595": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA02476049": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA02721425": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA02348936": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA00975613": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA01949188": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA00869167": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA01792056": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	"EFTA01087760": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21: Black's Bank of America banker", mentions: {leon_black: true, bank_of_america: true}}
	// p.12 fn.21 and fn.23: internal Bank of America document on Black's credit line.
	"EFTA01448363": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.12 fn.21 and fn.23: internal Bank of America document on Black's accounts", mentions: {leon_black: true, bank_of_america: true}}
	// p.12 fn.22: email by Black family office staff about his Bank of America banker.
	"EFTA00989951": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.12 fn.22: Black family office, Bank of America statement", mentions: {leon_black: true, bank_of_america: true}}
	// p.13 fn.24-25: Bank of America loans to Black; Epstein / Black family office emails.
	"EFTA00605904": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.13 fn.24-25: Bank of America loans to Black", mentions: {leon_black: true, bank_of_america: true, epstein: true}}
	// p.13 fn.26: email from the head of Black's family office to Epstein.
	"EFTA01132605": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.13 fn.26: Black family office to Epstein about a loan", mentions: {leon_black: true, epstein: true}}
	// p.21 fn.66-67: 2011 JPMC Global Corporate Security report on MC2.
	"EFTA01480940": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.21 fn.66-67: 2011 JPMC security report on MC2 and Epstein", mentions: {jp_morgan: true, mc2_agency: true, epstein: true}}
	// p.28 fn.96, p.29 fn.97-98: Staley / Epstein emails.
	"EFTA00894079": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.28 fn.96: Staley to Epstein, 2010", mentions: {jes_staley: true, epstein: true}}
	"EFTA00746255": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.29 fn.97: Epstein email, 2010", mentions: {epstein: true}}
	"EFTA01300356": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.29 fn.98: Staley to Epstein, 2009", mentions: {jes_staley: true, epstein: true}}
	// p.42 fn.142/144, p.43 fn.146-147: JPMC bankers and Epstein on Black business.
	"EFTA00370319": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.42 fn.142: JPMC banker to Epstein's office about Black's family office, 2014", mentions: {jp_morgan: true, leon_black: true, epstein: true}}
	"EFTA00679926": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.42 fn.144: JPMC banker to Epstein about a credit line for Black, 2015", mentions: {jp_morgan: true, leon_black: true, epstein: true}}
	"EFTA00633809": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.43 fn.146: Epstein and a JPMC banker about Black, 2014", mentions: {jp_morgan: true, leon_black: true, epstein: true, paul_barrett: true}}
	"EFTA02387413": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.43 fn.146: Epstein and a JPMC banker about Black, 2014", mentions: {jp_morgan: true, leon_black: true, epstein: true, paul_barrett: true}}
	"EFTA01922351": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.43 fn.147: Epstein to the head of Black's family office", mentions: {leon_black: true, epstein: true, paul_barrett: true}}
	// p.46 fn.167, p.50 fn.177: Deutsche Bank compliance on Indyke's cash withdrawals.
	"EFTA01352785": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.46 fn.167: Deutsche Bank compliance on Indyke's withdrawals, 2017", mentions: {deutsche_bank: true, darren_indyke: true}}
	"EFTA01352796": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.50 fn.177: Deutsche Bank compliance meeting on Indyke's withdrawals, 2017", mentions: {deutsche_bank: true, darren_indyke: true}}
	// p.48 fn.173, p.49 fn.174-176: Deutsche Bank onboarding of Epstein.
	"EFTA01344411": _sfcStub & {doc_type: "email", description: "Email cited in the Senate Finance report (2026-08-04), p.48 fn.173: Deutsche Bank bankers on Epstein moving assets from JPMC, 2013", mentions: {deutsche_bank: true, jp_morgan: true, epstein: true}}
	"EFTA01344990": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.49 fn.174: Deutsche Bank slide deck on Epstein as a client", mentions: {deutsche_bank: true, epstein: true}}
	"EFTA01344574": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.49 fn.175: Deutsche Bank slide deck on Epstein as a client", mentions: {deutsche_bank: true, epstein: true}}
	"EFTA01460765": _sfcStub & {description: "EFTA document cited in the Senate Finance report (2026-08-04), p.49 fn.176: 2014 Deutsche Bank list of largest private-banking clients", mentions: {deutsche_bank: true, epstein: true}}
}

_sfcStub: {
	doc_type: *"efta_release" | "email"
	source:   "DOJ EFTA via Senate Finance report (2026-08-04)"
	...
}
