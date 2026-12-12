// HAND-CURATED
// SRC-016 Senate Finance evidence citations (ADR-005/006/008). Ticket 24.
// Hand-curated 2026-12-09 from "Looking the Other Way" (2026-08-04),
// registered as SFC-wyden-report-2026-08-04 in senate_finance_documents.cue.
// Page numbers are the report's printed pages (= PDF page index).
//
// Entities: "documentary" for the report, and for each EFTA document whose
// citing passage names the entity. Only entities whose role the report
// discusses are cited; trump (p.53, passing reference) is in the report's
// mentions but not cited.
// Flows: cited only where payer, payee and amount match the report.
// "financial_record" where the report's figures come from Treasury SARs or
// bank records it reviewed; "documentary" otherwise.
//
// Not cited, for a human to decide:
//   - estate_restitution_fund ($121M): not in the report.
//   - dubin_epstein_investments: p.43-44 says JPMC SARs show transactions
//     between Epstein and the Dubin family, details confidential; no
//     direction or amount.
//   - apollo_epstein_advisory, staley_jpmorgan_facilitation: the report
//     documents no such payment.
//   - Money movements with no flow in the graph (not created): Epstein to
//     Maxwell, $31M incl. ~$25M via JPMC (p.16, p.20); Epstein to MC2, $1M in
//     2005 (p.21); JPMC to Epstein, $15M Highbridge introduction fee (p.43);
//     Black to USVI, $62.5M settlement (p.13).
//
// Names in the report that are not graph entities (Comments only, ADR-006;
// no candidates raised): bankers Jamie Dimon, Mary Erdoes, Stephen Cutler,
// John Duffy, Mary Casey, Paul Morris, Justin Nelson, [withheld candidate], David
// Brigstocke, Jeff Matusow, Jane Heller, Karen Weiss, Stewart Oldfield, Chip
// Packard, Patrick McHugh; Harry Beller (Epstein accountant, p.15, p.51-54);
// Eileen Alexanderson (Black family office, p.13); Black-side account holders
// [withheld candidate], [withheld candidate], Black Family Partners, Narrows Holding,
// Elysium Management (p.10); Epstein entities Southern Financial (p.49), Air
// Ghislaine (p.21), HBRK Associates (p.52); BNY Mellon / Pershing (p.60).
package creeps

entities: {
	// p.3, p.9-15 (Black payments, BofA SARs), p.57-59 (settlement, refusal)
	bank_of_america: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA00842296":                "documentary" // p.12 fn.21
		"EFTA00975612":                "documentary" // p.12 fn.21
		"EFTA00988595":                "documentary" // p.12 fn.21
		"EFTA02476049":                "documentary" // p.12 fn.21
		"EFTA02721425":                "documentary" // p.12 fn.21
		"EFTA02348936":                "documentary" // p.12 fn.21
		"EFTA00975613":                "documentary" // p.12 fn.21
		"EFTA01949188":                "documentary" // p.12 fn.21
		"EFTA00869167":                "documentary" // p.12 fn.21
		"EFTA01792056":                "documentary" // p.12 fn.21
		"EFTA01087760":                "documentary" // p.12 fn.21
		"EFTA01448363":                "documentary" // p.12 fn.21, fn.23
		"EFTA00989951":                "documentary" // p.12 fn.22
		"EFTA00605904":                "documentary" // p.13 fn.24-25
	}
	// p.3, p.9, p.15-44 (134 accounts, SARs, executives), p.57-60
	jp_morgan: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA01480940":                "documentary" // p.21 fn.66-67
		"EFTA00370319":                "documentary" // p.42 fn.142
		"EFTA00679926":                "documentary" // p.42 fn.144
		"EFTA00633809":                "documentary" // p.43 fn.146
		"EFTA02387413":                "documentary" // p.43 fn.146
		"EFTA01344411":                "documentary" // p.48 fn.173
	}
	// p.3, p.10, p.44-51 (accounts 2013-2018, SARs, NYDFS order), p.58, p.60
	deutsche_bank: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA01352785":                "documentary" // p.46 fn.167
		"EFTA01344411":                "documentary" // p.48 fn.173
		"EFTA01344990":                "documentary" // p.49 fn.174
		"EFTA01344574":                "documentary" // p.49 fn.175
		"EFTA01460765":                "documentary" // p.49 fn.176
		"EFTA01352796":                "documentary" // p.50 fn.177
	}
	// p.60: Staley forced out as Barclays CEO
	barclays: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.5: Apollo board report on Black's payments
	apollo: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.10, p.14-15: recipient of Black's payments; USVI tax filings
	southern_trust: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.10: recipient of Black's payments at JPMC
	financial_trust: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.45: wires to Butterfly Trust beneficiaries (quoting the NYDFS order)
	butterfly_trust: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.43: JPMC's Highbridge acquisition
	highbridge_capital: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.21: $1M from Epstein in 2005
	mc2_agency: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA01480940":                "documentary" // p.21 fn.66-67
	}

	// p.3-67 throughout
	epstein: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA00605904":                "documentary" // p.13 fn.24-25
		"EFTA01132605":                "documentary" // p.13 fn.26
		"EFTA01480940":                "documentary" // p.21 fn.66-67
		"EFTA00894079":                "documentary" // p.28 fn.96
		"EFTA00746255":                "documentary" // p.29 fn.97
		"EFTA01300356":                "documentary" // p.29 fn.98
		"EFTA00370319":                "documentary" // p.42 fn.142
		"EFTA00679926":                "documentary" // p.42 fn.144
		"EFTA00633809":                "documentary" // p.43 fn.146
		"EFTA02387413":                "documentary" // p.43 fn.146
		"EFTA01922351":                "documentary" // p.43 fn.147
		"EFTA01344411":                "documentary" // p.48 fn.173
		"EFTA01344990":                "documentary" // p.49 fn.174
		"EFTA01344574":                "documentary" // p.49 fn.175
		"EFTA01460765":                "documentary" // p.49 fn.176
	}
	// p.5, p.9-15, p.24, p.34, p.40-43, p.57-61
	leon_black: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA00842296":                "documentary" // p.12 fn.21
		"EFTA00975612":                "documentary" // p.12 fn.21
		"EFTA00988595":                "documentary" // p.12 fn.21
		"EFTA02476049":                "documentary" // p.12 fn.21
		"EFTA02721425":                "documentary" // p.12 fn.21
		"EFTA02348936":                "documentary" // p.12 fn.21
		"EFTA00975613":                "documentary" // p.12 fn.21
		"EFTA01949188":                "documentary" // p.12 fn.21
		"EFTA00869167":                "documentary" // p.12 fn.21
		"EFTA01792056":                "documentary" // p.12 fn.21
		"EFTA01087760":                "documentary" // p.12 fn.21
		"EFTA01448363":                "documentary" // p.12 fn.21, fn.23
		"EFTA00989951":                "documentary" // p.12 fn.22
		"EFTA00605904":                "documentary" // p.13 fn.24-25
		"EFTA01132605":                "documentary" // p.13 fn.26
		"EFTA00370319":                "documentary" // p.42 fn.142
		"EFTA00679926":                "documentary" // p.42 fn.144
		"EFTA00633809":                "documentary" // p.43 fn.146
		"EFTA02387413":                "documentary" // p.43 fn.146
		"EFTA01922351":                "documentary" // p.43 fn.147
	}
	// p.5, p.16, p.23, p.27-34, p.43, p.59-60
	jes_staley: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA00894079":                "documentary" // p.28 fn.96
		"EFTA01300356":                "documentary" // p.29 fn.98
	}
	// p.5, p.15, p.45-47, p.50-53: cash withdrawals, signatory, co-executor
	darren_indyke: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA01352785":                "documentary" // p.46 fn.167
		"EFTA01352796":                "documentary" // p.50 fn.177
	}
	// p.5, p.15, p.50-53: signatory, co-executor
	richard_kahn: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.15-16, p.20, p.44: JPMC accounts; $31M from Epstein
	maxwell: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.15: JPMC account holder among Epstein associates
	nadia_marcinkova: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.43-44: Highbridge sale to JPMC; transactions with Epstein in JPMC SARs
	glenn_dubin: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.44 (as Eva Andersson-Dubin): estate beneficiary
	eva_dubin: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.33, p.43: JPMC/Epstein business pursuit involving Gates
	bill_gates: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.21 (as Jean Luc Brunel): founder of MC2
	brunel: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.16 (as Alex Acosta): 2008 non-prosecution agreement
	acosta: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}

	// Ticket 18: entities promoted 2026-12-09 from the review queue. Some of
	// them appear in the "not graph entities" list in the header above,
	// which predates their promotion.
	// p.26, p.49: JPMC then Deutsche Bank banker for Epstein
	paul_morris: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.49, p.51: Deutsche Bank relationship manager for Epstein
	stewart_oldfield: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.5, p.15, p.51-54: Epstein's accountant, power of attorney at JPMC
	harry_beller: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.23-24, p.32: JPMC executive overseeing Epstein's accounts
	mary_erdoes: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.16: JPMC CEO
	jamie_dimon: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.23-24: JPMC executive
	john_duffy: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.13: head of Black's family office, correspondence with Epstein
	eileen_alexanderson: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}

	// Ticket 51: entities promoted 2026-12-10 from the review queue.
	// p.5, p.42-43: JPMC banker who met Epstein about Black's business
	paul_barrett: evidence: {
		"SFC-wyden-report-2026-08-04": "documentary"
		"EFTA00633809":                "documentary" // p.43 fn.146
		"EFTA02387413":                "documentary" // p.43 fn.146
		"EFTA01922351":                "documentary" // p.43 fn.147
	}
	// p.10 fn.14: a holder of the Black accounts at Bank of America
	debra_black: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// Ticket 99: p.45 (NY DFS consent order) and the p.58 settlements table
	ny_dfs: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	usvi_government: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	epstein_victims: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
}

flows: {
	// p.5 ($158M, Apollo board report), p.9-10 ($169.8M in 18 wires
	// 2012-2017 per BofA SARs), p.14 ($166M of Southern Trust revenue
	// 2013-2017). The flow's period (2000-2015) is not the report's.
	black_to_epstein: evidence: {"SFC-wyden-report-2026-08-04": "financial_record"}
	// p.15-16: 134 JPMC accounts 1998-2013; >5,000 wires, ~$1.1B (JPMC SARs)
	epstein_jp_morgan: evidence: {"SFC-wyden-report-2026-08-04": "financial_record"}
	// p.44-45: primary bank 2013-2019, >$250M of wires flagged in SARs;
	// p.48: ~$200M moved from JPMC in 2013
	epstein_deutsche_bank: evidence: {"SFC-wyden-report-2026-08-04": "financial_record"}
	// p.45, p.58: $150M NYDFS fine (2020 consent order)
	deutsche_bank_fine: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	// p.58 table (sourced to press). Ticket 99 gave these flows their real
	// recipients (usvi_government, epstein_victims); before, the destination
	// was a stand-in entity the report never names.
	jp_morgan_usvi_settlement: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	jp_morgan_victim_settlement: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	deutsche_bank_victim_settlement: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
	estate_victim_settlement: evidence: {"SFC-wyden-report-2026-08-04": "documentary"}
}
