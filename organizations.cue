// HAND-CURATED: first written by scripts/generate_cue.py from DugganUSA API discovery (2026-02);
// edited by hand since, so don't re-run generate_cue.py over it.
// Organizations — companies, shell companies, foundations, law firms.
package creeps

entities: {

	southern_trust: {
		name: "Southern Trust"
		"@type": {Organization: true, ShellCompany: true}
		cluster: "shell"
		mention_count: 1000
		role: "Shell company — trust vehicle"
		connections: {epstein: true, mark_epstein: true, wexner: true}
		evidence: {}
	}

	financial_trust: {
		name: "Financial Trust Company"
		"@type": {Organization: true, ShellCompany: true}
		cluster: "shell"
		mention_count: 1000
		role: "Trust company — financial vehicle"
		connections: {epstein: true}
		evidence: {}
		notes: "1000+ hits."
	}

	gratitude_america: {
		name: "Gratitude America"
		"@type": {Organization: true, Foundation: true}
		cluster: "shell"
		mention_count: 219
		role: "Epstein-linked foundation"
		connections: {epstein: true}
		evidence: {}
	}

	butterfly_trust: {
		name: "Butterfly Trust"
		"@type": {Organization: true, ShellCompany: true}
		cluster: "shell"
		mention_count: 158
		role: "Trust vehicle"
		connections: {epstein: true}
		evidence: {}
	}

	couq_foundation: {
		name: "COUQ Foundation"
		"@type": {Organization: true, Foundation: true}
		cluster: "shell"
		mention_count: 146
		role: "Epstein-linked foundation"
		connections: {epstein: true}
		evidence: {}
	}

	highbridge_capital: {
		name: "Highbridge Capital"
		"@type": {Organization: true, HedgeFund: true}
		cluster: "hedge_fund"
		mention_count: 140
		role: "Glenn Dubin's hedge fund"
		connections: {glenn_dubin: true, epstein: true}
		evidence: {}
	}

	terramar: {
		name: "Terramar Project"
		"@type": {Organization: true, Foundation: true}
		cluster: "core"
		mention_count: 111
		role: "Maxwell's ocean conservation nonprofit"
		connections: {maxwell: true, epstein: true}
		evidence: {}
		notes: "Last e-filed IRS return: tax year 2018 (IRS990-455091884-201812, no final-return indicator); no longer on the IRS EO BMF (December 2026). When it dissolved is unverified; an earlier note dated it after Maxwell's 2020 arrest without a source."
	}

	harvard_university: {
		name: "Harvard University"
		"@type": {Organization: true}
		cluster: "academia"
		mention_count: 62
		role: "Academic institution — Epstein donations"
		location: {lat: 42.374, lon: -71.117, address: "Cambridge, MA"}
		connections: {
			larry_summers: true
			martin_nowak: true
			steven_pinker: true
			epstein: true
		}
		evidence: {}
	}

	dechert_llp: {
		name: "Dechert LLP"
		"@type": {Organization: true, LawFirm: true}
		cluster: "legal"
		mention_count: 45
		role: "Law firm — $158M investigation"
		connections: {leon_black: true, epstein: true}
		evidence: {EFTA02730996: "documentary"}
	}

	apollo: {
		name: "Apollo Global Management"
		"@type": {Organization: true, InvestmentFirm: true}
		cluster: "financial"
		mention_count: 30
		role: "Private equity — Black & Harris"
		connections: {leon_black: true, josh_harris: true, epstein: true}
		connection_details: {
			epstein: {confidence: "low", rel_type: "associate", notes: "Through Leon Black, per the review Apollo commissioned (EFTA02730996); maintainer decision 2026-12-10 (ticket 84)"}
		}
		evidence: {}
	}

	mc2_agency: {
		name: "MC2 Model Management"
		"@type": {Organization: true, ModelingAgency: true}
		cluster: "core"
		mention_count: 26
		role: "Brunel's modeling agency"
		connections: {brunel: true, epstein: true, maxwell: true}
		evidence: {}
	}

	coatue_management: {
		name: "Coatue Management"
		"@type": {Organization: true, HedgeFund: true}
		cluster: "hedge_fund"
		mention_count: 46
		role: "Laffont's hedge fund"
		connections: {philippe_laffont: true}
		evidence: {}
	}

	victoria_secret: {
		name: "Victoria's Secret"
		"@type": {Organization: true}
		cluster: "financial"
		mention_count: 38
		role: "L Brands subsidiary — Wexner connection"
		connections: {wexner: true, l_brands: true, epstein: true}
		evidence: {}
	}

	cantor_fitzgerald: {
		name: "Cantor Fitzgerald"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "financial"
		mention_count: 358
		role: "Financial services — Lutnick CEO"
		connections: {howard_lutnick: true}
		evidence: {}
	}

	l_brands: {
		name: "L Brands"
		"@type": {Organization: true}
		cluster: "financial"
		mention_count: 1000
		role: "Wexner's retail conglomerate"
		connections: {wexner: true, victoria_secret: true, epstein: true}
		evidence: {}
	}

	honeycomb: {
		name: "Honeycomb"
		"@type": {Organization: true, ShellCompany: true}
		cluster: "shell"
		mention_count: 10
		role: "Investment vehicle — Steve Cohen $10M"
		connections: {steve_cohen: true, epstein: true}
		evidence: {}
	}

	clinton_foundation: {
		name: "Clinton Foundation"
		"@type": {Organization: true, Foundation: true}
		cluster: "political"
		mention_count: 544
		role: "Clinton charitable foundation"
		connections: {bill_clinton: true, chelsea_clinton: true}
		evidence: {}
	}

	kyara: {
		name: "Kyara"
		"@type": {Organization: true, ShellCompany: true}
		cluster: "shell"
		mention_count: 292
		role: "Shell company — minimal information"
		connections: {epstein: true}
		evidence: {}
	}

	liquid_funding: {
		name: "Liquid Funding"
		"@type": {Organization: true, ShellCompany: true}
		cluster: "shell"
		mention_count: 334
		role: "Financial vehicle"
		connections: {epstein: true}
		evidence: {}
	}

	blockchain_capital: {
		name: "Blockchain Capital"
		"@type": {Organization: true, InvestmentFirm: true}
		cluster: "crypto"
		mention_count: 27
		role: "Crypto VC — Bart Stephens"
		connections: {bart_stephens: true, brock_pierce: true, epstein: true}
		evidence: {}
	}

	valar_ventures: {
		name: "Valar Ventures"
		"@type": {Organization: true, ShellCompany: true, InvestmentFirm: true}
		cluster: "shell"
		mention_count: 104
		role: "Investment vehicle — $40M, Thiel invested $4.45M+"
		connections: {peter_thiel: true, epstein: true}
		evidence: {}
	}

	palantir: {
		name: "Palantir Technologies"
		"@type": {Organization: true}
		cluster: "tech"
		mention_count: 1
		role: "Peter Thiel's data analytics company"
		connections: {peter_thiel: true}
		evidence: {}
	}

	blockstream: {
		name: "Blockstream"
		"@type": {Organization: true}
		cluster: "crypto"
		mention_count: 4
		role: "Bitcoin infrastructure company — Adam Back CEO"
		connections: {adam_back: true}
		evidence: {}
	}

	rothschild_geneva: {
		name: "Rothschild Geneva"
		"@type": {Organization: true, FinancialInstitution: true, FinancialEnabler: true}
		mention_count: 109
		cluster: "financial"
		role: "Geneva banking — Epstein financial relationship"
		connections: {epstein: true}
		evidence: {"DB-SDNY-0005122": "financial_record"}
		notes: "On visualization but zero direct hits in corpus."
	}

	// Recipients of settlements and fines (ticket 99): the flows in flows.cue
	// used a stand-in destination before. Senate Finance citations are in
	// senate_finance_evidence.cue.
	ny_dfs: {
		name: "New York State Department of Financial Services"
		aliases: ["NY DFS", "NYDFS"]
		"@type": {Organization: true}
		cluster: "doj"
		role: "State banking regulator — 2020 consent order with Deutsche Bank"
		connections: {deutsche_bank: true}
		connection_details: {
			deutsche_bank: {confidence: "high", rel_type: "legal", evidence: {"SFC-wyden-report-2026-08-04": true}, notes: "$150M fine under a 2020 consent order (Senate Finance report p.45)"}
		}
		evidence: {}
	}

	usvi_government: {
		name: "Government of the U.S. Virgin Islands"
		aliases: ["USVI"]
		"@type": {Organization: true}
		cluster: "doj"
		role: "Territorial government — civil suit against the Epstein estate; settlement with JP Morgan"
		connections: {jp_morgan: true, epstein: true}
		connection_details: {
			jp_morgan: {confidence: "high", rel_type: "legal", evidence: {"SFC-wyden-report-2026-08-04": true}, notes: "$75M settlement (Senate Finance report p.58 table)"}
			epstein: {confidence: "high", rel_type: "legal", evidence: {"USVI-2020-COMPLAINT": true}, notes: "Attorney General's civil complaint against the estate"}
		}
		evidence: {"USVI-2020-COMPLAINT": "court_filing"}
	}

	epstein_victims: {
		name: "Epstein victims (settlement classes and funds)"
		"@type": {Organization: true}
		cluster: "victim"
		role: "Recipients of settlements with Epstein victims, as a group; names no individual"
		connections: {jp_morgan: true, deutsche_bank: true, epstein: true}
		connection_details: {
			jp_morgan: {confidence: "high", rel_type: "legal", evidence: {"SFC-wyden-report-2026-08-04": true}, notes: "$290M settlement with Epstein victims (Senate Finance report p.58 table)"}
			deutsche_bank: {confidence: "high", rel_type: "legal", evidence: {"SFC-wyden-report-2026-08-04": true}, notes: "$75M settlement with Epstein victims (Senate Finance report p.58 table)"}
			epstein: {confidence: "high", rel_type: "legal", evidence: {"SFC-wyden-report-2026-08-04": true}, notes: "Estate settlements with Epstein victims (Senate Finance report p.58 table)"}
		}
		evidence: {}
	}
}
