// HAND-CURATED: first written by scripts/generate_cue.py from DugganUSA API discovery (2026-02);
// edited by hand since, so don't re-run generate_cue.py over it.
// Financial institutions — banks subpoenaed or involved.
package creeps

entities: {

	deutsche_bank: {
		name: "Deutsche Bank"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 1000
		role: "Primary banking relationship — fined $150M over Epstein failures"
		connections: {epstein: true, jes_staley: true, ny_dfs: true, epstein_victims: true}
		evidence: {}
		notes: "DB-SDNY prefix docs = Deutsche Bank subpoena production."
	}

	jp_morgan: {
		name: "JP Morgan Chase"
		aliases: ["JPMorgan Chase", "J.P. Morgan Chase"]
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 1000
		role: "Banking relationship — $290M victims / $75M USVI settlements"
		connections: {epstein: true, jes_staley: true, usvi_government: true, epstein_victims: true}
		evidence: {}
		notes: "$290M settlement with Epstein victims and $75M with the US Virgin Islands (2023; corrected 2026-12-09 per Senate Finance report p.58)."
	}

	bank_of_america: {
		name: "Bank of America"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 936
		role: "Financial institution — Epstein accounts"
		connections: {epstein: true}
		evidence: {}
	}

	wells_fargo: {
		name: "Wells Fargo"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 808
		role: "Financial institution — Epstein/Maxwell accounts"
		connections: {epstein: true, maxwell: true}
		evidence: {}
	}

	ubs: {
		name: "UBS"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 672
		role: "Swiss bank — Epstein/Maxwell accounts"
		connections: {epstein: true, maxwell: true, rothschild_geneva: true}
		evidence: {}
	}

	credit_suisse: {
		name: "Credit Suisse"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 634
		role: "Swiss bank — Epstein accounts"
		connections: {epstein: true}
		evidence: {}
	}

	citibank: {
		name: "Citibank"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 534
		role: "Financial institution"
		connections: {epstein: true}
		evidence: {}
	}

	hsbc: {
		name: "HSBC"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 499
		role: "Financial institution"
		connections: {epstein: true}
		evidence: {}
	}

	barclays: {
		name: "Barclays"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 359
		role: "UK bank — Jes Staley connection"
		connections: {epstein: true, jes_staley: true}
		evidence: {}
	}

	bear_stearns: {
		name: "Bear Stearns"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 211
		role: "Epstein's early career employer"
		connections: {epstein: true}
		evidence: {}
		notes: "Where Epstein started on Wall Street. Collapsed 2008."
	}

	goldman_sachs: {
		name: "Goldman Sachs"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 194
		role: "Financial institution"
		connections: {epstein: true, kathryn_ruemmler: true}
		evidence: {}
	}

	morgan_stanley: {
		name: "Morgan Stanley"
		"@type": {Organization: true, FinancialInstitution: true}
		cluster: "banking"
		mention_count: 164
		role: "Financial institution"
		connections: {epstein: true}
		evidence: {}
	}
}
