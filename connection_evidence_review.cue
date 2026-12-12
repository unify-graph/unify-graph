// HAND-CURATED: reviewer decisions; candidate lists and applied citations are written by scripts/connection_evidence.py.
// Candidate citations for unevidenced connections (ticket 76).
//
// connection_evidence_review: per connected pair (lo < hi) with no registered
// document cited on either direction's connection_details, the registered
// documents whose `mentions` include both entities, strongest doc_type first.
// Reviewers set `decision` to "accept" or "reject" and change nothing else:
// `python3 -I scripts/connection_evidence.py` rewrites this file and keeps
// every decision. A pair with no candidates is listed as [].
//
// connection_evidence_applied: rebuilt from the accepted candidates by
// `python3 -I scripts/connection_evidence.py --apply`; validate.cue merges it
// into connection_details.<B>.evidence. Strength by doc_type: court_filing ->
// court_filing; financial_record, investment_record -> financial_record;
// deposition, grand_jury_transcript -> testimonial; report, fbi_report,
// grand_jury_exhibit, registry_record, efta_release -> documentary; flight_log,
// email, text_message, photograph -> same name; unknown -> unverified.
// It never sets `confidence` and never adds a connection.
package creeps

connection_evidence_review: {
	acosta: alberto_gonzales: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	acosta: brad_edwards: [
		{doc_id: "doe_v_epstein", doc_type: "court_filing", decision: "pending"},
	]
	acosta: epstein: [
		{doc_id: "doe_v_epstein", doc_type: "court_filing", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	acosta: ken_starr: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
	]
	acosta: marie_villafana: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	acosta: trump: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	adam_back: blockstream: []
	adam_back: epstein: [
		{doc_id: "DB-SDNY-0000478", doc_type: "financial_record", decision: "pending"},
	]
	adriana_ross: epstein: []
	adriana_ross: maxwell: []
	alberto_gonzales: epstein: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	alfredo_rodriguez: el_brillo_way: [
		{doc_id: "PBSO-2005-INVESTIGATION", doc_type: "report", decision: "pending"},
	]
	alfredo_rodriguez: epstein: [
		{doc_id: "PBSO-2005-INVESTIGATION", doc_type: "report", decision: "pending"},
	]
	alfredo_rodriguez: janusz_banasiak: []
	alfredo_rodriguez: juan_alessi: [
		{doc_id: "PBSO-2005-INVESTIGATION", doc_type: "report", decision: "pending"},
	]
	andrew_farkas: epstein: [
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "accept"},
	]
	apollo: epstein: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "EFTA02730996", doc_type: "report", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	apollo: josh_harris: [
		{doc_id: "EFTA00010710", doc_type: "email", decision: "pending"},
	]
	apollo: leon_black: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "EFTA02730996", doc_type: "report", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	bank_of_america: epstein: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "accept"},
		{doc_id: "EFTA00605904", doc_type: "efta_release", decision: "pending"},
	]
	barclays: epstein: [
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "reject"},
	]
	barclays: jes_staley: [
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	bart_stephens: blockchain_capital: []
	bart_stephens: brock_pierce: []
	bart_stephens: epstein: []
	bear_stearns: epstein: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
	]
	bill_barr: epstein: [
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
	]
	bill_barr: geoffrey_berman: []
	bill_barr: mcc_manhattan: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
		{doc_id: "MCC-DOJ-2019-DEATH", doc_type: "report", decision: "reject"},
	]
	bill_barr: trump: [
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	bill_clinton: chelsea_clinton: [
		{doc_id: "IRS990-311580204-201812", doc_type: "financial_record", decision: "accept"},
		{doc_id: "IRS990-311580204-202012", doc_type: "financial_record", decision: "pending"},
		{doc_id: "IRS990-311580204-202212", doc_type: "financial_record", decision: "pending"},
		{doc_id: "IRS990-311580204-202312", doc_type: "financial_record", decision: "pending"},
		{doc_id: "IRS990-311580204-202412", doc_type: "financial_record", decision: "pending"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
	]
	bill_clinton: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "pending"},
	]
	bill_clinton: harvey_weinstein: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
	]
	bill_clinton: kevin_spacey: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "accept"},
	]
	bill_clinton: little_st_james: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "reject"},
	]
	bill_clinton: lolita_express: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "pending"},
	]
	bill_clinton: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "pending"},
	]
	bill_clinton: obama: [
		{doc_id: "FEC-2008-bill_clinton", doc_type: "financial_record", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	bill_clinton: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	bill_clinton: wexner: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	bill_gates: boris_nikolic: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	bill_gates: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	bill_gates: larry_summers: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
	]
	bill_gates: steven_pinker: []
	bill_gates: zorro_ranch: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "reject"},
	]
	bill_richardson: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	bill_richardson: george_mitchell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
	]
	blockchain_capital: brock_pierce: []
	blockchain_capital: epstein: []
	boris_nikolic: epstein: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00873874", doc_type: "efta_release", decision: "pending"},
	]
	brad_edwards: epstein: [
		{doc_id: "doe_v_epstein", doc_type: "court_filing", decision: "pending"},
		{doc_id: "edwards_v_epstein", doc_type: "court_filing", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "accept"},
	]
	brad_edwards: jack_scarola: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
	]
	brad_edwards: paul_cassell: []
	brad_edwards: sigrid_mccawley: []
	brad_edwards: virginia_giuffre: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
	]
	brett_ratner: epstein: [
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	brice_gordon: epstein: []
	brock_pierce: epstein: []
	brock_pierce: maxwell: []
	brunel: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	brunel: lolita_express: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	brunel: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "reject"},
	]
	brunel: mc2_agency: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	brunel: sigrid_mccawley: []
	butterfly_trust: epstein: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	cantor_fitzgerald: howard_lutnick: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00020515", doc_type: "efta_release", decision: "pending"},
	]
	casey_wasserman: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	casey_wasserman: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	chelsea_clinton: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "reject"},
	]
	chelsea_clinton: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "accept"},
	]
	citibank: epstein: []
	coatue_management: philippe_laffont: []
	couq_foundation: epstein: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
	]
	credit_suisse: epstein: []
	dalton_school: epstein: [
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "accept"},
	]
	dalton_school: wexner: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
	]
	darren_indyke: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	darren_indyke: richard_kahn: [
		{doc_id: "IRS990-660789697-201812", doc_type: "financial_record", decision: "accept"},
		{doc_id: "IRS990-660789697-202012", doc_type: "financial_record", decision: "pending"},
		{doc_id: "IRS990-660789697-202212", doc_type: "financial_record", decision: "pending"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	david_copperfield: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "EFTA00013505", doc_type: "efta_release", decision: "reject"},
	]
	dechert_llp: epstein: [
		{doc_id: "EFTA02730996", doc_type: "report", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	dershowitz: epstein: [
		{doc_id: "CL-4355835-1", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4355835-1367", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4355835-1371", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4502088-1", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4502088-435", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4502088-478", doc_type: "court_filing", decision: "pending"},
		{doc_id: "brown_v_maxwell", doc_type: "court_filing", decision: "accept"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	dershowitz: ken_starr: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	dershowitz: laura_menninger: [
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	dershowitz: lolita_express: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	dershowitz: obama: [
		{doc_id: "FEC-2004-dershowitz", doc_type: "financial_record", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	dershowitz: paul_cassell: []
	dershowitz: sarah_kellen: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	dershowitz: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	dershowitz: virginia_giuffre: [
		{doc_id: "CL-4355835-1", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4355835-1367", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4355835-1371", doc_type: "court_filing", decision: "pending"},
		{doc_id: "brown_v_maxwell", doc_type: "court_filing", decision: "pending"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	deutsche_bank: epstein: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA01344411", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA01344574", doc_type: "efta_release", decision: "pending"},
		{doc_id: "EFTA01344990", doc_type: "efta_release", decision: "pending"},
		{doc_id: "EFTA01460765", doc_type: "efta_release", decision: "pending"},
	]
	deutsche_bank: jes_staley: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "reject"},
	]
	donald_barr: epstein: []
	donald_barr: trump: []
	east_71st: epstein: [
		{doc_id: "WEXNER-MANSION-DEED", doc_type: "financial_record", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
	]
	east_71st: maxwell: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
	]
	east_71st: wexner: [
		{doc_id: "WEXNER-MANSION-DEED", doc_type: "financial_record", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
	]
	ehud_barak: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	ehud_barak: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	ehud_barak: peter_thiel: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
	]
	el_brillo_way: epstein: [
		{doc_id: "PBSO-2005-INVESTIGATION", doc_type: "report", decision: "pending"},
	]
	el_brillo_way: juan_alessi: [
		{doc_id: "PBSO-2005-INVESTIGATION", doc_type: "report", decision: "pending"},
	]
	elon_musk: epstein: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	elon_musk: jeff_bezos: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	elon_musk: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
	]
	elon_musk: peter_thiel: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
	]
	elon_musk: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	emmy_taylor: epstein: []
	emmy_taylor: maxwell: []
	epstein: eva_dubin: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	epstein: financial_trust: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "accept"},
	]
	epstein: geoffrey_berman: [
		{doc_id: "EFTA02731082", doc_type: "report", decision: "pending"},
	]
	epstein: george_mitchell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	epstein: george_stephanopoulos: []
	epstein: glenn_dubin: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	epstein: goldman_sachs: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
	]
	epstein: gordon_brown: []
	epstein: gratitude_america: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: harvard_university: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
	]
	epstein: harvey_weinstein: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
	]
	epstein: highbridge_capital: [
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	epstein: honeycomb: [
		{doc_id: "DB-SDNY-0008151", doc_type: "investment_record", decision: "pending"},
	]
	epstein: howard_lutnick: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00020515", doc_type: "efta_release", decision: "pending"},
	]
	epstein: hsbc: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
	]
	epstein: jack_scarola: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
	]
	epstein: james_comey: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	epstein: janusz_banasiak: []
	epstein: jeff_bezos: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	epstein: jes_staley: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00894079", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA01300356", doc_type: "email", decision: "pending"},
	]
	epstein: joichi_ito: [
		{doc_id: "DB-SDNY-0003972", doc_type: "financial_record", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
	]
	epstein: josh_harris: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
	]
	epstein: jp_morgan: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-noel-2026-05-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00370319", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA00633809", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA00679926", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA01344411", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA02387413", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA01480940", doc_type: "efta_release", decision: "pending"},
	]
	epstein: juan_alessi: [
		{doc_id: "PBSO-2005-INVESTIGATION", doc_type: "report", decision: "pending"},
	]
	epstein: kathryn_ruemmler: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00833425", doc_type: "efta_release", decision: "pending"},
		{doc_id: "EFTA00876407", doc_type: "efta_release", decision: "pending"},
		{doc_id: "EFTA02605800", doc_type: "efta_release", decision: "pending"},
	]
	epstein: katie_couric: []
	epstein: ken_starr: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	epstein: kevin_spacey: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
	]
	epstein: kushner: []
	epstein: kyara: []
	epstein: l_brands: [
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: larry_summers: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
	]
	epstein: lawrence_krauss: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
	]
	epstein: leon_botstein: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: lesley_groff: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "EFTA02731039", doc_type: "report", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA01811747", doc_type: "email", decision: "pending"},
		{doc_id: "EFTA00876407", doc_type: "efta_release", decision: "pending"},
	]
	epstein: liquid_funding: []
	epstein: little_st_james: [
		{doc_id: "USVI-2020-COMPLAINT", doc_type: "court_filing", decision: "pending"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
	]
	epstein: lolita_express: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "pending"},
	]
	epstein: mar_a_lago: [
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: marie_villafana: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	epstein: mark_epstein: [
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: martin_nowak: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: marvin_minsky: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
	]
	epstein: maxwell: [
		{doc_id: "CL-4355835-1", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4355835-1367", doc_type: "court_filing", decision: "pending"},
		{doc_id: "CL-4355835-1371", doc_type: "court_filing", decision: "pending"},
		{doc_id: "USVI-2020-COMPLAINT", doc_type: "court_filing", decision: "pending"},
		{doc_id: "brown_v_maxwell", doc_type: "court_filing", decision: "pending"},
		{doc_id: "giuffre_v_maxwell_sdny", doc_type: "court_filing", decision: "pending"},
		{doc_id: "giuffre_v_maxwell_unsealing", doc_type: "court_filing", decision: "pending"},
		{doc_id: "us_v_maxwell", doc_type: "court_filing", decision: "pending"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-maxwell-2026-02-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-noel-2026-05-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00008631", doc_type: "grand_jury_transcript", decision: "pending"},
		{doc_id: "EFTA00008708", doc_type: "grand_jury_transcript", decision: "pending"},
		{doc_id: "EFTA00008744", doc_type: "grand_jury_transcript", decision: "pending"},
		{doc_id: "EFTA00008920", doc_type: "grand_jury_transcript", decision: "pending"},
		{doc_id: "EFTA00008716", doc_type: "grand_jury_exhibit", decision: "pending"},
		{doc_id: "EFTA00008863", doc_type: "grand_jury_exhibit", decision: "pending"},
		{doc_id: "EFTA00008874", doc_type: "grand_jury_exhibit", decision: "pending"},
		{doc_id: "EFTA00008892", doc_type: "grand_jury_exhibit", decision: "pending"},
		{doc_id: "EFTA00008998", doc_type: "grand_jury_exhibit", decision: "pending"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "pending"},
	]
	epstein: mc2_agency: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA01480940", doc_type: "efta_release", decision: "pending"},
	]
	epstein: mcc_manhattan: [
		{doc_id: "HOC-noel-2026-05-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
		{doc_id: "MCC-DOJ-2019-DEATH", doc_type: "report", decision: "pending"},
	]
	epstein: melania_trump: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
	]
	epstein: merwin_de_la_cruz: []
	epstein: michael_milken: []
	epstein: morgan_stanley: []
	epstein: mort_zuckerman: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	epstein: nadia_marcinkova: [
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "reject"},
	]
	epstein: naomi_campbell: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
	]
	epstein: obama: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	epstein: pam_bondi: [
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: paul_cassell: []
	epstein: peggy_siegal: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
	]
	epstein: peter_mandelson: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
	]
	epstein: peter_thiel: [
		{doc_id: "DB-SDNY-0004924", doc_type: "investment_record", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
	]
	epstein: philippe_laffont: [
		{doc_id: "DB-SDNY-0007748", doc_type: "financial_record", decision: "pending"},
	]
	epstein: reid_hoffman: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "EFTA02731039", doc_type: "report", decision: "reject"},
		{doc_id: "EFTA01925403", doc_type: "email", decision: "reject"},
	]
	epstein: richard_branson: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
	]
	epstein: richard_kahn: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
		{doc_id: "EFTA00833425", doc_type: "efta_release", decision: "pending"},
	]
	epstein: robert_maxwell: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: robert_mueller: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	epstein: rothschild_geneva: [
		{doc_id: "DB-SDNY-0005122", doc_type: "financial_record", decision: "pending"},
	]
	epstein: sarah_ferguson: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: sarah_kellen: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: sergey_brin: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	epstein: seth_lloyd: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
	]
	epstein: sigrid_mccawley: [
		{doc_id: "giuffre_v_maxwell_sdny", doc_type: "court_filing", decision: "pending"},
	]
	epstein: southern_trust: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	epstein: stephen_hawking: []
	epstein: steve_bannon: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "EFTA00027289", doc_type: "text_message", decision: "pending"},
	]
	epstein: steve_cohen: [
		{doc_id: "DB-SDNY-0008151", doc_type: "investment_record", decision: "pending"},
	]
	epstein: steven_pinker: []
	epstein: terramar: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "reject"},
	]
	epstein: tom_pritzker: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	epstein: tony_blair: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
	]
	epstein: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-maxwell-2026-02-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	epstein: ubs: []
	epstein: valar_ventures: [
		{doc_id: "DB-SDNY-0004924", doc_type: "investment_record", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
	]
	epstein: victoria_secret: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: wells_fargo: []
	epstein: wexner: [
		{doc_id: "WEXNER-MANSION-DEED", doc_type: "financial_record", decision: "pending"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: woody_allen: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	epstein: zorro_ranch: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "accept"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "NM-AG-2019-ZORRO", doc_type: "report", decision: "pending"},
	]
	eva_dubin: glenn_dubin: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	geoffrey_berman: robert_mueller: []
	glenn_dubin: highbridge_capital: [
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	glenn_dubin: obama: [
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	glenn_dubin: virginia_giuffre: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	goldman_sachs: kathryn_ruemmler: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
	]
	harvard_university: larry_summers: []
	harvard_university: martin_nowak: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
	]
	harvard_university: steven_pinker: []
	harvard_university: wexner: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	harvey_weinstein: maxwell: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
	]
	harvey_weinstein: obama: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	harvey_weinstein: trump: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	honeycomb: steve_cohen: [
		{doc_id: "DB-SDNY-0008151", doc_type: "investment_record", decision: "pending"},
	]
	howard_lutnick: little_st_james: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
	]
	howard_lutnick: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	jack_scarola: maxwell: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
	]
	jack_scarola: paul_cassell: []
	jack_scarola: sigrid_mccawley: []
	jack_scarola: virginia_giuffre: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
	]
	james_comey: robert_mueller: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	james_comey: trump: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	janusz_banasiak: juan_alessi: []
	jeff_bezos: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	jes_staley: jp_morgan: [
		{doc_id: "CL-65894178-1", doc_type: "court_filing", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "accept"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	jes_staley: obama: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	joichi_ito: reid_hoffman: []
	josh_harris: leon_black: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
	]
	juan_alessi: maxwell: []
	juan_alessi: wexner: []
	kathryn_ruemmler: obama: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
	]
	kevin_spacey: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
	]
	kushner: melania_trump: []
	kushner: trump: []
	l_brands: victoria_secret: [
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	l_brands: wexner: [
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	larry_summers: martin_nowak: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	larry_summers: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
	]
	larry_summers: obama: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	laura_menninger: maxwell: [
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
	]
	laura_menninger: sigrid_mccawley: []
	lawrence_krauss: martin_nowak: [
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	lawrence_krauss: stephen_hawking: []
	lawrence_krauss: steven_pinker: []
	leon_black: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	leon_black: michael_milken: []
	lesley_groff: maxwell: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	lesley_groff: reid_hoffman: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "EFTA02731039", doc_type: "report", decision: "reject"},
	]
	lesley_groff: sarah_kellen: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	little_st_james: maxwell: [
		{doc_id: "USVI-2020-COMPLAINT", doc_type: "court_filing", decision: "reject"},
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "reject"},
	]
	little_st_james: prince_andrew: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
	]
	lolita_express: maxwell: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "reject"},
	]
	lolita_express: prince_andrew: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "reject"},
	]
	lolita_express: trump: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
	]
	mar_a_lago: maxwell: [
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	mar_a_lago: trump: [
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	mark_epstein: southern_trust: [
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	martin_nowak: steven_pinker: []
	marvin_minsky: seth_lloyd: []
	marvin_minsky: virginia_giuffre: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
	]
	maxwell: mc2_agency: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "reject"},
	]
	maxwell: melania_trump: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
	]
	maxwell: nadia_marcinkova: [
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "reject"},
	]
	maxwell: naomi_campbell: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
	]
	maxwell: peggy_siegal: [
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
	]
	maxwell: peter_mandelson: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "reject"},
	]
	maxwell: prince_andrew: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "FLIGHT-LOGS-N908JE", doc_type: "flight_log", decision: "pending"},
	]
	maxwell: robert_maxwell: [
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	maxwell: sarah_ferguson: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	maxwell: sarah_kellen: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	maxwell: sigrid_mccawley: [
		{doc_id: "giuffre_v_maxwell_sdny", doc_type: "court_filing", decision: "pending"},
	]
	maxwell: steven_pinker: []
	maxwell: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bondi-2026-05-29", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-maxwell-2026-02-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
		{doc_id: "SFC-wyden-report-2026-08-04", doc_type: "report", decision: "pending"},
	]
	maxwell: ubs: []
	maxwell: wells_fargo: []
	melania_trump: trump: [
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-lutnick-2026-05-06", doc_type: "deposition", decision: "reject"},
	]
	nadia_marcinkova: sarah_kellen: [
		{doc_id: "EFTA00040089", doc_type: "efta_release", decision: "reject"},
	]
	obama: tom_pritzker: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	obama: trump: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "reject"},
	]
	palantir: peter_thiel: []
	paul_cassell: sigrid_mccawley: []
	paul_cassell: virginia_giuffre: []
	paul_morris: tazia_smith: []
	paul_morris: vahe_stepanian: []
	peter_mandelson: tony_blair: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
	]
	peter_thiel: reid_hoffman: [
		{doc_id: "HOC-black-2026-06-26", doc_type: "deposition", decision: "reject"},
	]
	peter_thiel: valar_ventures: [
		{doc_id: "DB-SDNY-0004924", doc_type: "investment_record", decision: "pending"},
	]
	prince_andrew: sarah_ferguson: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	prince_andrew: virginia_giuffre: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-barr-2025-08-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	rothschild_geneva: ubs: []
	sarah_kellen: wexner: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-staley-2026-07-24", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
	sigrid_mccawley: virginia_giuffre: [
		{doc_id: "giuffre_v_maxwell_sdny", doc_type: "court_filing", decision: "pending"},
	]
	sigrid_mccawley: wexner: []
	southern_trust: wexner: [
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-kahn-2026-03-11", doc_type: "deposition", decision: "reject"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "reject"},
	]
	steve_bannon: trump: [
		{doc_id: "HOC-band-2026-06-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-bill-clinton-2026-02-27", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-gates-2026-06-10", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-groff-2026-06-09", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-hillary-clinton-2026-02-26", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-ruemmler-2026-07-15", doc_type: "deposition", decision: "pending"},
	]
	victoria_secret: wexner: [
		{doc_id: "HOC-indyke-2026-03-19", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-waitt-2026-04-30", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-wexner-2026-02-18", doc_type: "deposition", decision: "pending"},
		{doc_id: "HOC-majority-report-2026-11-10", doc_type: "report", decision: "pending"},
	]
}

connection_evidence_applied: {
	acosta: epstein: {"HOC-majority-report-2026-11-10": "documentary"}
	acosta: trump: {"HOC-hillary-clinton-2026-02-26": "testimonial"}
	alberto_gonzales: epstein: {"HOC-hillary-clinton-2026-02-26": "testimonial"}
	andrew_farkas: epstein: {"HOC-staley-2026-07-24": "testimonial"}
	apollo: epstein: {"EFTA02730996": "documentary"}
	bank_of_america: epstein: {"SFC-wyden-report-2026-08-04": "documentary"}
	barclays: jes_staley: {"HOC-majority-report-2026-11-10": "documentary"}
	bear_stearns: epstein: {"HOC-kahn-2026-03-11": "testimonial"}
	bill_barr: epstein: {"HOC-majority-report-2026-11-10": "documentary"}
	bill_barr: trump: {"HOC-barr-2025-08-18": "testimonial"}
	bill_clinton: chelsea_clinton: {"IRS990-311580204-201812": "financial_record"}
	bill_clinton: epstein: {"HOC-bill-clinton-2026-02-27": "testimonial"}
	bill_clinton: maxwell: {"HOC-bill-clinton-2026-02-27": "testimonial"}
	bill_gates: boris_nikolic: {"HOC-gates-2026-06-10": "testimonial"}
	bill_gates: epstein: {"HOC-gates-2026-06-10": "testimonial"}
	bill_gates: larry_summers: {"HOC-gates-2026-06-10": "testimonial"}
	bill_richardson: epstein: {"HOC-black-2026-06-26": "testimonial"}
	boris_nikolic: epstein: {"HOC-gates-2026-06-10": "testimonial"}
	brad_edwards: epstein: {"HOC-bill-clinton-2026-02-27": "testimonial"}
	brunel: epstein: {"HOC-majority-report-2026-11-10": "documentary"}
	brunel: mc2_agency: {"HOC-kahn-2026-03-11": "testimonial"}
	butterfly_trust: epstein: {"HOC-kahn-2026-03-11": "testimonial"}
	cantor_fitzgerald: howard_lutnick: {"HOC-lutnick-2026-05-06": "testimonial"}
	chelsea_clinton: maxwell: {"HOC-waitt-2026-04-30": "testimonial"}
	couq_foundation: epstein: {"HOC-kahn-2026-03-11": "testimonial"}
	dalton_school: epstein: {"HOC-black-2026-06-26": "testimonial"}
	darren_indyke: epstein: {"HOC-indyke-2026-03-19": "testimonial"}
	darren_indyke: richard_kahn: {"IRS990-660789697-201812": "financial_record"}
	dechert_llp: epstein: {"EFTA02730996": "documentary"}
	dershowitz: epstein: {"HOC-groff-2026-06-09": "testimonial", "brown_v_maxwell": "court_filing"}
	dershowitz: virginia_giuffre: {"HOC-ruemmler-2026-07-15": "testimonial"}
	deutsche_bank: epstein: {"HOC-kahn-2026-03-11": "testimonial"}
	east_71st: epstein: {"HOC-kahn-2026-03-11": "testimonial"}
	ehud_barak: epstein: {"HOC-black-2026-06-26": "testimonial"}
	epstein: financial_trust: {"SFC-wyden-report-2026-08-04": "documentary"}
	epstein: george_mitchell: {"HOC-black-2026-06-26": "testimonial"}
	epstein: glenn_dubin: {"HOC-kahn-2026-03-11": "testimonial"}
	epstein: gratitude_america: {"HOC-kahn-2026-03-11": "testimonial"}
	epstein: howard_lutnick: {"HOC-lutnick-2026-05-06": "testimonial"}
	epstein: jes_staley: {"HOC-staley-2026-07-24": "testimonial"}
	epstein: joichi_ito: {"HOC-majority-report-2026-11-10": "documentary"}
	epstein: jp_morgan: {"HOC-staley-2026-07-24": "testimonial"}
	epstein: lawrence_krauss: {"HOC-majority-report-2026-11-10": "documentary"}
	epstein: maxwell: {"HOC-majority-report-2026-11-10": "documentary"}
	epstein: wexner: {"HOC-kahn-2026-03-11": "testimonial"}
	eva_dubin: epstein: {"HOC-gates-2026-06-10": "testimonial"}
	harvard_university: epstein: {"HOC-majority-report-2026-11-10": "documentary"}
	harvard_university: martin_nowak: {"HOC-majority-report-2026-11-10": "documentary"}
	highbridge_capital: epstein: {"HOC-staley-2026-07-24": "testimonial"}
	jes_staley: jp_morgan: {"HOC-majority-report-2026-11-10": "documentary"}
	kathryn_ruemmler: epstein: {"HOC-ruemmler-2026-07-15": "testimonial"}
	kevin_spacey: bill_clinton: {"HOC-bill-clinton-2026-02-27": "testimonial"}
	leon_black: apollo: {"EFTA02730996": "documentary"}
	little_st_james: epstein: {"HOC-staley-2026-07-24": "testimonial"}
	mcc_manhattan: epstein: {"HOC-majority-report-2026-11-10": "documentary"}
	seth_lloyd: epstein: {"HOC-majority-report-2026-11-10": "documentary"}
	zorro_ranch: epstein: {"HOC-kahn-2026-03-11": "testimonial"}
}
