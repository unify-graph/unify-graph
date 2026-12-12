// HAND-CURATED
// Human review decisions for the reconcile scripts.
//
// scripts/wikidata_reconcile.py, opensanctions_reconcile.py, littlesis_enrich.py,
// sec_edgar.py and gleif_sweep.py read this field (cue export -e reconcile_review .) through
// scripts/reconcile_common.py and never write it. It is the only place a
// review decision lives: the overlays they generate (external_ids.cue,
// opensanctions_ids.cue, littlesis_ids.cue, sec_ids.cue, gleif_ids.cue) are rebuilt from the
// accepted IDs plus this file, so a rerun cannot undo a decision.
//
// Per entity, per source:
//   confirmed: ID to use, overriding whatever the script finds.
//   rejected:  {ID: reason}. The script never accepts these IDs.
//   none:      reason no valid ID exists. The script proposes nothing.
//   notes:     free text, copied into the overlay as comments.
//
// Scripts keep every ID already in an overlay unless it is rejected here, and
// refuse to change or drop one without a matching entry. What a script may
// add on its own differs: Wikidata/OpenSanctions only an exact QID match whose
// names agree (name-only candidates go to the review queue in the results
// JSON); LittleSis a unique shared-matcher hit; SEC an EDGAR/Wikidata
// agreement or an exact unique EDGAR match; GLEIF an identifier route (Wikidata
// P1278, the SEC CIK's EDGAR name) or an exact unique name + jurisdiction match
// (see each script's docstring).
package creeps

#ReviewDecision: {
	confirmed?: string
	rejected?: [string]: string
	none?:  string
	notes?: [...string]
}

reconcile_review: {
	wikidata: [string]:      #ReviewDecision
	opensanctions: [string]: #ReviewDecision
	littlesis: [string]:     #ReviewDecision
	sec: [string]:           #ReviewDecision
	gleif: [string]:         #ReviewDecision
}

// Every review key must name a defined entity.
_unknownReviewKeys: [
	for src, m in reconcile_review for id, _ in m if entities[id] == _|_ {"\(src).\(id)"},
] & []

// external_ids field each review section governs.
_reviewField: {wikidata: "wikidata", opensanctions: "opensanctions", littlesis: "littlesis", sec: "sec_cik", gleif: "lei"}

// The overlays must carry every confirmed ID and no rejected one, so a hand
// edit or a stale overlay fails cue vet instead of contradicting a review.
// (Replaces the guarantee the deleted hand file sec_ids_reviewed.cue gave.)
_confirmedNotInOverlay: [
	for src, m in reconcile_review for id, d in m if d.confirmed != _|_
	let got = *entities[id].external_ids[_reviewField[src]] | ""
	if got != d.confirmed {"\(src).\(id): overlay has \"\(got)\", review confirms \(d.confirmed)"},
] & []
_rejectedInOverlay: [
	for src, m in reconcile_review for id, d in m if d.rejected != _|_
	let got = *entities[id].external_ids[_reviewField[src]] | ""
	if d.rejected[got] != _|_ {"\(src).\(id): overlay has rejected \(got)"},
] & []

_noWikidata: "No valid Wikidata item found in the 2026-02-06 review."

reconcile_review: wikidata: {
	adriana_ross: none:      _noWikidata
	alfredo_rodriguez: none: _noWikidata
	bart_stephens: none:     _noWikidata
	brad_edwards: none:      _noWikidata
	butterfly_trust: none:   _noWikidata
	couq_foundation: none:   _noWikidata
	el_brillo_way: none:     _noWikidata
	emmy_taylor: none:       _noWikidata
	gratitude_america: none: _noWikidata
	honeycomb: none:         _noWikidata
	jack_scarola: none:      _noWikidata
	janusz_banasiak: none:   _noWikidata
	juan_alessi: none:       _noWikidata
	kyara: none:             _noWikidata
	laura_menninger: none:   _noWikidata
	marie_villafana: none:   _noWikidata
	mc2_agency: none:        _noWikidata
	southern_trust: none:    _noWikidata

	// Top-1 search hits from the unreviewed rerun swept into 6274f93,
	// each replacing a reviewed QID.
	steve_cohen: rejected: Q512330:              "Steve Cohen, US congressman; Steven A. Cohen is Q590212."
	gordon_brown: rejected: Q651186:             "Replaced reviewed Q10648 (Gordon Brown, UK PM) in 6274f93."
	george_mitchell: rejected: Q108531605:       "Replaced reviewed Q368920 (George J. Mitchell, US senator) in 6274f93."
	george_stephanopoulos: rejected: Q102115615: "Replaced reviewed Q1655924 (George Stephanopoulos) in 6274f93."
	martin_nowak: rejected: Q1904662:            "Replaced reviewed Q87451 (Harvard professor) in 6274f93."
	paul_cassell: rejected: Q26197347:           "Replaced reviewed Q7150777 (Paul G. Cassell, federal judge) in 6274f93."
	pam_bondi: {
		confirmed: "Q7128915"
		notes:     ["Pam Bondi, Florida Attorney General 2011-2019, born 1965-11-17 (verified in yente 2026-12-09)."]
	}
	boris_nikolic: notes: ["Q115276076 is right (Wikidata notes: Scientific Adviser, bgC3); OpenSanctions merges it with an unrelated Montenegrin official."]
}

reconcile_review: opensanctions: {
	adam_back: {
		rejected: "pl-wanted-af0f9dea2c49ac98b2706aace7c32bf6b1d53775": "Polish wanted list, \"PEK ADAM\" born 1980; not the British cryptographer."
		none: "Q348671 is not in OpenSanctions (opensanctions.org/entities/Q348671 404, 2026-12-10); \"Adam R Black\" (TX medical exclusions) is a different person."
	}
	adriana_ross: {
		rejected: Q75448879: "Ross Adrian Knatchbull-Hugessen, born 1969."
		none:  "No OpenSanctions record (2026-12-10): candidates are \"Adrian Christopher Roos\" (ZA legislator), \"Aljosha Adrian Gross\" and \"ADRIANA ROSA ROSALES TIRADO\", all different people."
		notes: ["Earlier run: za-pmg (South African parliament) match, also a different person."]
	}
	alfredo_rodriguez: {
		rejected: "us-finra-a064dfc6c866e561cc3ff801399fb8e46432740b": "FINRA-barred \"ALFRED RODRIGUEZ\"; different name and person."
		none: "No OpenSanctions record for Epstein's house manager (2026-12-10): FINRA and HHS/SAM namesakes only, nothing links any to him."
	}
	bill_gates: rejected: Q4912157:      "Billy Bates, baseball player born 1963."
	boris_nikolic: rejected: Q115276076: "yente merges the right Wikidata item with me-gov-39e3b23600bae5bff0ae1cee4c568b8ce17326fe, a Montenegrin tourism official, so the record shows a false PEP position."
	brad_edwards: {
		rejected: "us-fed-excl-brad-edward-joseph-15241-pittsburgh": "HHS/SAM exclusion for \"Brad Edward Joseph\", a Pittsburgh chiropractor; not the Florida attorney."
		none: "No OpenSanctions record for the Florida attorney (2026-12-10): candidates are Brady namesakes (HHS/SAM, Wikidata Q1253873)."
	}
	brunel: notes: ["Earlier run: cz-person \"Jean-Luc Tuzes\" (score 0.71), not Jean-Luc Brunel."]
	epstein: rejected: "us-finra-jeffrey-r-epstein": "FINRA action against \"JEFFREY R. EPSTEIN\"; Jeffrey E. Epstein is Q2904131."
	epstein: rejected: Q2904131:                     _osDeadWD
	epstein: none: _osNonePerson
	gordon_brown: rejected: Q3110844:                                             "Gord Brown, Canadian MP; Gordon Brown is Q10648."
	honeycomb: rejected: "NK-Poq3A5s28W42jiYD6bPeQv":                             "Honeycomb Portal LLC (FINRA/SEC); not Steve Cohen's Honeycomb fund."
	janusz_banasiak: rejected: Q97665614:                                         "Janusz Basiak, Polish politician born 1938."
	juan_alessi: rejected: "br-pep-92020a0707bd109a0f80cacbfa6711fe5275a4cc":     "Brazilian PEP \"JUAN ALEX TESTONI\"; not Epstein's house manager."
	leon_botstein: rejected: Q16105285:                                           "David Bornstein, Australian politician."
	marie_villafana: rejected: Q69898508:                                         "Mari Carmen Maeztu, Spanish politician."
	martin_nowak: rejected: "pl-wanted-04d1be47a2547de9e2d61e1dfb2bc13b93a103ee": "Polish wanted list, \"NOWAK MARCIN\" born 1987; not the Harvard professor."
	philippe_laffont: rejected: Q65587193:                                        "Frédéric Laffont, French politician."
	richard_branson: rejected: {
		"usplum-6a84238ab637bd0effbcb649c5f342737667b657": "Plum Book entry for Richard Brandon, CFTC CFO."
		"plural-c80052d90d153e3b624cd745bb05ee969419a0b5": "Brandon Prichard, North Dakota state legislator born 2001; kept by the earlier review, caught by the 2026-12-09 sanity sweep."
	}
	robert_maxwell: rejected: {
		Q333246:  "Robert Sheckley, sci-fi author. The right Maxwell is Q333468, not in the civic index."
		Q2743288: "Kenneth Maxwell, historian."
	}
	sarah_ferguson: rejected: Q16728956:                                      "Sarah Ferguson, Jersey politician; the Duchess of York is Q55720."
	sarah_kellen: rejected: "us-fed-excl-sarah-da-salvia-keller-33186-miami": "HHS/SAM exclusion for \"SARAH DA SALVIA KELLER\"; different person."
	sergey_brin: rejected: Q120855335:                                        "\"Birin Sergej Yurevich\", Wagner PMC member born 1991; Sergey Brin is Q92764."
	sergey_brin: rejected: Q92764:                                            _osDeadWD
	sergey_brin: none: _osNonePerson
	stephen_hawking: rejected: Q7326327: "Richard Hawkins, Bishop of Crediton."
	steve_cohen: {
		rejected: Q512330: "Steve Cohen, US congressman; Steven A. Cohen is Q590212."
		none: "Q590212 is not in OpenSanctions (opensanctions.org/entities/Q590212 404, 2026-12-10); \"Steve Chen\", OCC \"Cohen, Steven\" and \"Stephen Cohen\" are namesakes."
	}
	trump: rejected: Q3713655: "Donald Trump Jr.; Donald Trump is Q22686."

	// Ticket 52 (2026-12-10): the remaining review queue. Absence checked on the
	// public opensanctions.org as well as the local yente index (Q22686 as control).
	jamie_dimon: none: "Not in OpenSanctions: Q922169 is absent from opensanctions.org (404, 2026-12-10), not just from the local index. \"Jami R. Dion\" (SAM/HHS) is a namesake."
	john_duffy: none:  "No OpenSanctions record for the JPMorgan executive (2026-12-10): \"John L. Duffy\" (HHS/SAM exclusions, born 1933), Michael Duffy (Q6829967) and Robert Duffy (Q2156924) are namesakes."
	michael_wolff: {
		none: "The journalist is Q6835425 (born 1953-08-27), not in OpenSanctions (404, 2026-12-10)."
		rejected: {
			Q1630670: "Michael Wolff, German philosopher born 1942."
			Q6828101: "Michael A. Wolff, American politician born 1945."
		}
	}
	paul_morris: none:              "No OpenSanctions record (2026-12-10): \"Raymond Paul MORRIS\" (SAM), \"THOMAS PAUL MORRIS\" (FINRA) and \"Paul Morris Watson\" are namesakes."
	sultan_ahmed_bin_sulayem: none: "No OpenSanctions record (2026-12-10): Q840815 is Muhammad ibn Sulayem (born 1961), and the Al Qasimi candidates are different people."
}

// Ticket 56 (2026-12-10): nine kept IDs that had vanished from OpenSanctions.
// None was merged: the full default export (20261210065435-gnr) carries none
// of them as an id or referent, and none appears in any of the 100 default
// deltas since 20261116. A rejection here means "dead", not "wrong entity".
_osDead:       "Dead in OpenSanctions as of 2026-12-10 (ticket 56): absent from the default collection (20261210065435-gnr, as id or referent) and from every default delta since 20261116; lift if it returns."
_osNonePerson: "No OpenSanctions record for this person as of 2026-12-10 (ticket 56); name search finds no candidate. Lift together with the QID rejection if the QID returns."
_osDeadWD:     "\(_osDead) Also absent from OpenSanctions' own wikidata dataset export (20261209134022-eya)."

reconcile_review: opensanctions: {
	barclays: {
		confirmed: "NK-htJBAz4wCHTG2979QPsELY"
		rejected: "NK-GdUbJjFjtSU2oouiUYGVsk": _osDead
		notes: ["Barclays PLC, chosen by identifiers, not name: its referent us-sec-cik-0000312069 is the graph's sec_cik, and its LEI 213800LBQA1Y9L22JB70 is on Wikidata Q245343 (P1278). Q245343 also lists G5GSEF7VJP5I7OUK5573, the LEI of Barclays Bank PLC (NK-5gNbpjFVDL7QAeVGFynbbo), the subsidiary; the group is kept. https://www.opensanctions.org/entities/NK-htJBAz4wCHTG2979QPsELY/"]
	}
	morgan_stanley: {
		confirmed: "NK-erui2AtZpSUo3YB6FYDiiS"
		rejected: "bic-MSSPBRS1": "\(_osDead) Its BIC country code (BR) also marks a Brazilian unit, not the parent."
		notes: ["Morgan Stanley, chosen by identifier, not name: its LEI IGJSJL3JD5P30I6NJZ34 (GLEIF referent lei-IGJSJL3JD5P30I6NJZ34) is on Wikidata Q334204 (P1278). The record carries CIK 0000751478 (EDGAR: MORGAN STANLEY INC/NY), not the graph's 0000895421; no default entity carries 0000895421. https://www.opensanctions.org/entities/NK-erui2AtZpSUo3YB6FYDiiS/"]
	}
	financial_trust: {
		rejected: "NK-8FKqCmJHS2gW8FgLPbrwKi": _osDead
		none: "No default entity (2026-12-10) carries its CIK 0001525605, LEI CKK88E24733DTGIKLS94 or QID Q65356059; the only name candidate, Village Bank and Trust Financial Corp (NK-V6d54bGjFnNEssFC3R2qCs), is a different bank. Lift if Epstein's Financial Trust Company appears."
	}
	highbridge_capital: rejected: "bic-HIGCUS31": _osDead
	l_brands: {
		rejected: "usgsa-s4mr3mf51": _osDead
		none: "No default entity (2026-12-10) carries its CIK 0000701985, LEI GR3KVMWVCR54YWQNXU90 or QID Q931354 (now Bath & Body Works); the only name candidate, L. Richardson Brands Company (NK-7PuTSAvptsqXgYKj5LxhPB, SAM exclusions), is a different company."
	}
	liquid_funding: rejected: "icijol-82004676": "\(_osDead) An ICIJ Offshore Leaks enrichment entity (Paradise Papers/Appleby), last archived 2026-06-12: http://web.archive.org/web/20260612210625/https://www.opensanctions.org/entities/icijol-82004676/"
	naomi_campbell: {
		rejected: Q199369: "\(_osDeadWD) She was in only as a Wikidata relative/associate of a Russian PEP (archived 2024-04-26: http://web.archive.org/web/20240426130845/https://www.opensanctions.org/entities/Q199369/)."
		none: _osNonePerson
	}
}

// Ticket 58 (2026-12-10): the review queue left by ticket 51's new entities.
// Absence checked on the public opensanctions.org search and entity pages as
// well as the local yente index (Q22686 as control).
reconcile_review: opensanctions: {
	brice_gordon: none: "No OpenSanctions record (2026-12-10): public search is empty; candidates Q5585684 (Canadian politician), Q4978247 (business executive born 1946) and a California medical exclusion are namesakes."
	david_mitchell: {
		rejected: {
			Q5237629:                                          "David Mitchell, English Conservative politician (1928-2014)."
			Q5235468:                                          "David J. Mitchell, Canadian politician born 1954."
			"usplum-f0e986da69a3040de4e68d51d24fae4e3b7b051a": "Plum Book entry for a NASA senior advisor; nothing links it to Mitchell Holdings."
		}
		none: "No OpenSanctions record for the Mitchell Holdings businessman (2026-12-10): no Wikidata item found for him; FINRA and HHS/SAM namesakes only, nothing links any to him."
	}
	martin_weinberg: none:   "The defence attorney is Q128797314 (born 1946), not in OpenSanctions (404 public and local, 2026-12-10); public search is empty and \"Stanley Weisberg\", \"Kristina Winberg\" are namesakes."
	noam_chomsky: confirmed: "Q9049"
	noam_chomsky: notes:     ["Same person: Q9049 is the American linguist and MIT professor born 1928-12-07 (wikidata dataset). https://www.opensanctions.org/entities/Q9049/"]
	paul_barrett: {
		rejected: Q7149243: "Paul Barrett, British singer and manager (1940-2019); not the J.P. Morgan banker."
		none: "No OpenSanctions record for the J.P. Morgan banker (2026-12-10): no Wikidata item found for him; SAM/NY medical exclusion candidates are namesakes."
	}
	richard_barnett: {
		rejected: {
			Q104742053:                   "Richard \"Bigo\" Barnett, January 6 participant; not the New York butler."
			"us-finra-richard-a-barnett": "FINRA action against \"RICHARD A. BARNETT\"; nothing links it to the butler."
		}
		none: "No OpenSanctions record (2026-12-10): exact-name candidates are namesakes."
	}
	steve_hanson: none: "No OpenSanctions record for the B.R. Guest restaurateur (2026-12-10): no Wikidata item found for him, public search for \"Steve Hanson\" and \"Stephen Hanson\" is empty; Q108743717 (Iowa legislator) and Q16193144 (Georgia state senator) are namesakes."
	tazia_smith: none:  "No OpenSanctions record (2026-12-10): public search is empty; the FINRA \"Tania\" Smith candidates are different names."
	vahe_stepanian: {
		rejected: {
			"am-hetq-10449": "Armenian official with surname Tsaturyan (Stepan is the patronymic); not the Deutsche Bank associate."
			Q4442021:        "Vahe Stepanyan, Armenian justice minister born 1948."
		}
		none: "No OpenSanctions record (2026-12-10): public search is empty."
	}
}

// LittleSis: reviewed 2026-12-09 against every same-name LittleSis entry
// (namesakes surfaced by the shared matcher's tie guard, ticket 11).
// littlesis_enrich.py applies these through reconcile_common (ticket 29).
reconcile_review: littlesis: {
	trump:       {confirmed: "15108", rejected: {"102193": "Donald Trump Jr.", "47307": "Donald L Trump, Roswell Park CEO"}}
	peter_thiel: {confirmed: "15408", rejected: {"323139": "Peter Thiel, AutoNation VP"}}
	steve_cohen: {
		confirmed: "14974"
		rejected: {
			"332489": "Steve Cohen, Elliott Management head trader; was held until 2026-12-09"
			"13199":  "Stephen Cohen, US Representative (Tennessee)"
			"79076":  "Steven M Cohen, former secretary to Gov. Cuomo"
			"83189":  "Steve Cohen, Cohen Law Group"
		}
		notes: ["Graph entity is Steven A. Cohen, Point72/SAC Capital (alias in people.cue)."]
	}
	alfredo_rodriguez: {confirmed: "360804", rejected: {"361377": "Alfredo Rodriguez, NY bail bondsman"}}
	brad_edwards:      {confirmed: "176931", rejected: {"179208": "Brad Edwards, ESPN analyst", "19025": "J Brad Edwards, lobbyist"}}
	gordon_brown:      {confirmed: "37814", rejected: {"54358": "Gordon Brown, parliamentary candidate", "434956": "Gordon Samuel Brown, Loomis CA"}}
	josh_harris:       {confirmed: "6143", rejected: {"164307": "Josh Harris, Future of Privacy Forum"}}
	robert_mueller:    {confirmed: "33484", rejected: {"331173": "Robert Mueller, insurance/banking executive", "78582": "Robert J Mueller, Urstadt Biddle director"}}
	geoffrey_berman:   {confirmed: "278532", rejected: {"176027": "Geoffrey L Berman, Development Specialists"}}
	marie_villafana:   {confirmed: "337781", notes: ["A. Marie Villafaña, AUSA S.D. Fla.; matches 'AUSA who worked under Acosta'."]}
	eva_dubin:         {confirmed: "37772", notes: ["Eva Andersson-Dubin, former Miss Sweden, wife of Glenn Dubin."]}
}

// SEC EDGAR CIKs: maintainer decisions 2026-12-09 on ticket 23's review list,
// checked against EDGAR submissions records. sec_edgar.py writes confirmed
// CIKs into sec_ids.cue and refuses to change an accepted CIK without an
// entry here (ticket 29; the hand file sec_ids_reviewed.cue is gone).
reconcile_review: sec: {
	apollo: {
		confirmed: "0001411494"
		notes:     ["Former Apollo Global Management LLC/Inc. (renamed Apollo Asset Management, Inc. in 2022): the legal entity during the Leon Black era. 0001858681 is the current Apollo Global Management, Inc. (post-2022 holding company)."]
	}
	credit_suisse: {confirmed: "0001159510", notes: ["CREDIT SUISSE GROUP AG (parent). 0001321482 'CREDIT SUISSE' is a 13G filer alias."]}
	ubs:           {confirmed: "0001114446", notes: ["UBS AG (the bank). Wikidata lists 0001610520 UBS Group AG, the holding company."]}
	victoria_secret: none: "Graph entity is the pre-2021 L Brands subsidiary, which had no CIK; 0001856437 is the 2021 spin-off. L Brands carries 0000701985."
	southern_trust: {
		none:     "No EDGAR filer found for Epstein's Southern Trust Company (USVI)."
		rejected: {"0000073124": "NORTHERN TRUST CORP, fuzzy name match only"}
	}
	highbridge_capital: {
		confirmed: "0000919185"
		rejected:  {"0000886925": "HIGHBRIDGE CAPITAL CORPORATION, Grand Cayman fund vehicle (FOCUSN/X-17A-5, last 2005)"}
	}
	bear_stearns:      {confirmed: "0000777001", notes: ["BEAR STEARNS COMPANIES INC (parent). 0000918134 is the broker-dealer subsidiary."]}
	cantor_fitzgerald: {confirmed: "0001024896", notes: ["CANTOR FITZGERALD, L.P. (parent, 13F filer). 0000017018 and 0001127534 are broker-dealer registrations."]}
	blockchain_capital: notes: ["Unresolved: 0001730474 Blockchain Capital Group, LLC (Sunnyvale, one Form D 2018) is plausible but unconfirmed; 0001808666 is a fund (Blockchain Capital V, LP). Nothing written."]
	honeycomb: {
		rejected: {"0001604374": "HoneyComb Corp, Wilsonville OR, unrelated"}
		notes:    ["Unresolved: 0001675688 Honeycomb Asset Management LP (NY, 13F) may be the vehicle (Steve Cohen $10M) but nothing confirms it. Nothing written."]
	}
}
