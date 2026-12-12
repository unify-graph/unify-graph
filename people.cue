// HAND-CURATED: first written by scripts/generate_cue.py from DugganUSA API discovery (2026-02);
// edited by hand since, so don't re-run generate_cue.py over it.
// People — all Person entities across all tiers.
// Tier 1: 100+ corpus hits. Tier 2: 10-99. Tier 3: <10.
package creeps

entities: {

	epstein: {
		name: "Jeffrey Epstein"
		"@type": {Person: true, CoreNetwork: true}
		cluster: "core"
		mention_count: 31363
		role: "Central node — convicted sex trafficker"
		connections: {
			maxwell: true
			brunel: true
			lesley_groff: true
			sarah_kellen: true
			nadia_marcinkova: true
			leon_black: true
			wexner: true
			steve_cohen: true
			josh_harris: true
			peter_thiel: true
			reid_hoffman: true
			prince_andrew: true
			david_copperfield: true
			glenn_dubin: true
			bill_richardson: true
			george_mitchell: true
			joichi_ito: true
			howard_lutnick: true
			trump: true
			kushner: true
			bill_clinton: true
			steve_bannon: true
			dershowitz: true
			ken_starr: true
			acosta: true
			bill_barr: true
			geoffrey_berman: true
			mark_epstein: true
			bill_gates: true
			jes_staley: true
			virginia_giuffre: true
			elon_musk: true
			jeff_bezos: true
			harvey_weinstein: true
			kevin_spacey: true
			ehud_barak: true
			woody_allen: true
			naomi_campbell: true
			sergey_brin: true
			larry_summers: true
			stephen_hawking: true
			martin_nowak: true
			lawrence_krauss: true
			marvin_minsky: true
			boris_nikolic: true
			alfredo_rodriguez: true
			juan_alessi: true
			janusz_banasiak: true
			peggy_siegal: true
			southern_trust: true
			financial_trust: true
			gratitude_america: true
			butterfly_trust: true
			couq_foundation: true
			deutsche_bank: true
			jp_morgan: true
			bear_stearns: true
			usvi_government: true
			epstein_victims: true
		}
		evidence: {EFTA02731082: "documentary"}
	}

	maxwell: {
		name: "Ghislaine Maxwell"
		"@type": {Person: true, CoreNetwork: true, Recruiter: true}
		cluster: "core"
		mention_count: 15306
		role: "Convicted co-conspirator — recruitment, grooming"
		connections: {
			epstein: true
			brunel: true
			lesley_groff: true
			sarah_kellen: true
			nadia_marcinkova: true
			prince_andrew: true
			virginia_giuffre: true
			bill_clinton: true
			trump: true
			terramar: true
			robert_maxwell: true
			emmy_taylor: true
			adriana_ross: true
			laura_menninger: true
		}
		evidence: {}
		connection_details: {
			epstein:           {confidence: "high", rel_type: "professional", notes: "Primary co-conspirator. Convicted of trafficking conspiracy."}
			brunel:            {confidence: "high", rel_type: "professional", notes: "MC2 modeling agency founder. Recruited models. Died in custody 2022."}
			lesley_groff:      {confidence: "high", rel_type: "professional", notes: "Both inner circle staff. Co-operated scheduling."}
			sarah_kellen:      {confidence: "high", rel_type: "professional", notes: "Both NPA immunity recipients. Inner circle."}
			nadia_marcinkova:  {confidence: "high", rel_type: "professional", notes: "Inner circle. NPA immunity recipient."}
			prince_andrew:     {confidence: "high", rel_type: "social", notes: "Long-standing social connection. Maxwell facilitated introductions."}
			virginia_giuffre:  {confidence: "high", rel_type: "alleged", notes: "Giuffre alleged Maxwell recruited and groomed her."}
			bill_clinton:      {confidence: "medium", rel_type: "social", notes: "Flight logs, social events. Clinton Foundation connections."}
			trump:             {confidence: "medium", rel_type: "social", notes: "Mar-a-Lago social circle. Attended events together."}
			robert_maxwell:    {confidence: "high", rel_type: "familial", notes: "Father. Media baron. Died 1991 under mysterious circumstances."}
		}
		notes: "Convicted Dec 2021. Serving 20-year sentence. SCOTUS denied cert Oct 2025. Filed habeas petition Dec 2025 citing 'substantial new evidence'. Pleaded Fifth to House Oversight Feb 2026. Offered clemency deal to Trump."
	}

	laura_menninger: {
		name: "Laura Menninger"
		"@type": {Person: true, LegalProtection: true}
		cluster: "legal"
		mention_count: 1000
		role: "Maxwell defense attorney"
		connections: {maxwell: true, sigrid_mccawley: true, dershowitz: true}
		evidence: {}
		notes: "1000+ hits. Maxwell trial defense team."
	}

	jes_staley: {
		name: "Jes Staley"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "banking"
		mention_count: 791
		role: "Former Barclays CEO — extensive Epstein relationship via JP Morgan"
		connections: {epstein: true, jp_morgan: true, barclays: true, deutsche_bank: true}
		evidence: {}
		notes: "791 hits. Left Barclays over Epstein ties. Previously at JP Morgan."
	}

	prince_andrew: {
		name: "Andrew Mountbatten-Windsor"
		aliases: ["Prince Andrew", "Duke of York"]
		"@type": {Person: true, Allegations: true, GovernmentOfficial: true}
		cluster: "allegations"
		mention_count: 441
		role: "Former Duke of York — stripped of titles Oct 2025, arrested Feb 2026"
		connections: {
			epstein: true
			maxwell: true
			virginia_giuffre: true
			sarah_ferguson: true
		}
		evidence: {}
		connection_details: {
			epstein:         {confidence: "high", rel_type: "social", evidence: {"FLIGHT-LOGS-N908JE": true}, notes: "Multiple visits to island and properties. Flight log evidence. Shared confidential UK trade information while serving as trade envoy."}
			maxwell:         {confidence: "high", rel_type: "social", notes: "Long-standing social relationship. Maxwell facilitated introductions."}
			virginia_giuffre: {confidence: "high", rel_type: "alleged", notes: "Civil suit settled for reported $12M in Feb 2022."}
			sarah_ferguson:  {confidence: "high", rel_type: "familial", notes: "Ex-wife. Fergie received $18K from Epstein to settle debts."}
		}
		notes: "Stripped of titles and honors by King Charles Oct 2025. Arrested Feb 19 2026 on suspicion of misconduct in public office — sharing confidential trade information with Epstein while UK trade envoy. First British royal arrested in 379 years. Released after ~11 hours, still under investigation."
	}

	lesley_groff: {
		name: "Lesley Groff"
		"@type": {Person: true, CoreNetwork: true, Scheduler: true}
		cluster: "staff"
		mention_count: 420
		role: "Scheduler — NPA immunity recipient"
		connections: {epstein: true, maxwell: true, reid_hoffman: true, sarah_kellen: true}
		connection_details: {
			reid_hoffman: {confidence: "low", notes: "Needs source: the meetings in the earlier role text are not in EFTA02731039, and no other registered document shows them. Maintainer decision 2026-12-12 (ticket 84)"}
		}
		evidence: {EFTA02731039: true}
	}

	sigrid_mccawley: {
		name: "Sigrid McCawley"
		"@type": {Person: true, LegalProtection: true}
		cluster: "legal"
		mention_count: 363
		role: "Victim attorney — Boies Schiller Flexner"
		connections: {
			virginia_giuffre: true
			brad_edwards: true
			jack_scarola: true
			laura_menninger: true
		}
		evidence: {}
		notes: "363 hits. Lead attorney for Virginia Giuffre."
	}

	trump: {
		name: "Donald Trump"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 743
		role: "Former/current President — 743 mentions in corpus"
		connections: {
			epstein: true
			maxwell: true
			kushner: true
			howard_lutnick: true
			steve_bannon: true
			bill_barr: true
			acosta: true
			melania_trump: true
			dershowitz: true
			mar_a_lago: true
		}
		evidence: {}
		notes: "743 mentions. Mar-a-Lago connection. Appointed Acosta as Labor Secretary."
	}

	leon_black: {
		name: "Leon Black"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "financial"
		mention_count: 270
		role: "Apollo Global co-founder — $158M+ to Epstein"
		connections: {
			epstein: true
			josh_harris: true
			apollo: true
			dechert_llp: true
			michael_milken: true
		}
		evidence: {"DB-SDNY-0002962": "financial_record"}
		connection_details: {
			epstein:        {confidence: "high", rel_type: "financial", evidence: {"DB-SDNY-0002962": true, "EFTA02730996": true}, period: "2000-2015", notes: "$158M+ over ~15 years. Dechert LLP investigation."}
			josh_harris:    {confidence: "high", rel_type: "professional", notes: "Apollo co-founders. Both had Epstein financial ties."}
			apollo:         {confidence: "high", rel_type: "professional", notes: "Co-founded Apollo Global Management 1990."}
			dechert_llp:    {confidence: "high", rel_type: "client", evidence: {"EFTA02730996": true}, notes: "Hired Dechert to investigate $158M payments."}
			michael_milken: {confidence: "medium", rel_type: "professional", notes: "Both in leveraged buyout / PE world. Connection details unclear."}
		}
	}

	brad_edwards: {
		name: "Brad Edwards"
		"@type": {Person: true, LegalProtection: true}
		cluster: "legal"
		mention_count: 255
		role: "Victim attorney — represented multiple Epstein accusers"
		connections: {
			virginia_giuffre: true
			sigrid_mccawley: true
			jack_scarola: true
			paul_cassell: true
			acosta: true
		}
		evidence: {}
		notes: "255 hits. Co-authored 'Relentless Pursuit.'"
	}

	dershowitz: {
		name: "Alan Dershowitz"
		"@type": {Person: true, LegalProtection: true, Allegations: true}
		cluster: "legal"
		mention_count: 214
		role: "Defense attorney — also named in allegations"
		connections: {
			epstein: true
			ken_starr: true
			virginia_giuffre: true
			laura_menninger: true
			trump: true
		}
		evidence: {}
		notes: "214 hits. Dual role: defense attorney AND accused by Giuffre."
	}

	mark_epstein: {
		name: "Mark Epstein"
		"@type": {Person: true}
		cluster: "family"
		mention_count: 209
		role: "Jeffrey Epstein's brother"
		connections: {epstein: true, southern_trust: true}
		evidence: {}
		notes: "209 hits. Real estate connections. Southern Trust involvement."
	}

	acosta: {
		name: "Alexander Acosta"
		"@type": {Person: true, GovernmentOfficial: true, Prosecutor: true}
		cluster: "doj"
		mention_count: 204
		role: "Former US Attorney SDFL — negotiated 2008 NPA"
		connections: {
			epstein: true
			ken_starr: true
			trump: true
			marie_villafana: true
			brad_edwards: true
		}
		evidence: {}
		notes: "204 hits. NPA deal widely criticized. Resigned as Labor Secretary 2019."
	}

	jack_scarola: {
		name: "Jack Scarola"
		"@type": {Person: true, LegalProtection: true}
		cluster: "legal"
		mention_count: 157
		role: "Attorney — represented Epstein victims"
		connections: {
			virginia_giuffre: true
			brad_edwards: true
			sigrid_mccawley: true
			paul_cassell: true
		}
		evidence: {}
		notes: "157 hits."
	}

	bill_clinton: {
		name: "Bill Clinton"
		aliases: ["William Jefferson Clinton"]  // legal name, as on IRS Form 990 returns (SRC-025)
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 129
		role: "Former President — flight logs, foundation connections"
		connections: {
			epstein: true
			maxwell: true
			trump: true
			chelsea_clinton: true
			clinton_foundation: true
			lolita_express: true
		}
		evidence: {}
		notes: "129 hits. Flight log connections. Photos found in Epstein home."
	}

	geoffrey_berman: {
		name: "Geoffrey Berman"
		"@type": {Person: true, GovernmentOfficial: true, Prosecutor: true}
		cluster: "doj"
		mention_count: 115
		role: "Former US Attorney SDNY — co-conspirators memo"
		connections: {epstein: true, bill_barr: true, robert_mueller: true}
		evidence: {EFTA02731082: true}
		notes: "Barr attempted to fire him during Epstein investigation."
	}

	wexner: {
		name: "Les Wexner"
		aliases: ["Leslie Wexner", "Leslie H. Wexner"]
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "financial"
		mention_count: 92
		role: "L Brands/Victoria's Secret — early Epstein patron"
		connections: {
			epstein: true
			l_brands: true
			victoria_secret: true
			southern_trust: true
		}
		evidence: {}
		notes: "92 hits. Granted Epstein power of attorney."
	}

	harvey_weinstein: {
		name: "Harvey Weinstein"
		"@type": {Person: true, Allegations: true}
		cluster: "allegations"
		mention_count: 89
		role: "Former film producer — parallel sex trafficking case"
		connections: {epstein: true, maxwell: true}
		evidence: {}
		notes: "89 hits. Separate conviction. Network overlap with Epstein."
	}

	robert_mueller: {
		name: "Robert Mueller"
		aliases: ["Robert S. Mueller", "Robert S. Mueller III"]
		"@type": {Person: true, GovernmentOfficial: true}
		cluster: "doj"
		mention_count: 85
		role: "Former FBI Director / Special Counsel"
		connections: {epstein: true, geoffrey_berman: true, james_comey: true}
		evidence: {}
		notes: "85 hits. FBI oversight during relevant periods."
	}

	alfredo_rodriguez: {
		name: "Alfredo Rodriguez"
		"@type": {Person: true, Informant: true}
		cluster: "staff"
		mention_count: 76
		role: "Former house manager — stole Epstein's black book"
		connections: {epstein: true, juan_alessi: true, janusz_banasiak: true}
		evidence: {}
		notes: "76 hits. Convicted of obstruction for hiding the black book. Died 2015."
	}

	kushner: {
		name: "Jared Kushner"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 75
		role: "Senior advisor — Kushner Companies"
		connections: {epstein: true, trump: true, melania_trump: true}
		evidence: {}
		notes: "75 hits."
	}

	robert_maxwell: {
		name: "Robert Maxwell"
		"@type": {Person: true}
		cluster: "family"
		mention_count: 72
		role: "Ghislaine's father — media magnate, died 1991"
		connections: {maxwell: true, epstein: true}
		evidence: {}
		notes: "72 hits. Died under suspicious circumstances 1991. Intelligence connections alleged."
	}

	brunel: {
		name: "Jean-Luc Brunel"
		"@type": {Person: true, CoreNetwork: true}
		cluster: "core"
		mention_count: 59
		role: "Modeling industry — MC2 Model Management"
		connections: {epstein: true, maxwell: true, mc2_agency: true}
		evidence: {}
		notes: "59 hits. Found dead in Paris jail Feb 2022."
	}

	paul_cassell: {
		name: "Paul Cassell"
		"@type": {Person: true, LegalProtection: true}
		cluster: "legal"
		mention_count: 57
		role: "Law professor / victim attorney"
		connections: {
			brad_edwards: true
			sigrid_mccawley: true
			jack_scarola: true
			virginia_giuffre: true
		}
		evidence: {}
		notes: "57 hits. University of Utah law professor."
	}

	ken_starr: {
		name: "Ken Starr"
		aliases: ["Kenneth Starr", "Kenneth W. Starr"]
		"@type": {Person: true, LegalProtection: true}
		cluster: "legal"
		mention_count: 57
		role: "Defense attorney — negotiated 2008 NPA"
		connections: {epstein: true, dershowitz: true, acosta: true}
		evidence: {}
		notes: "57 hits. Deceased 2022. Clinton impeachment prosecutor turned Epstein defender."
	}

	janusz_banasiak: {
		name: "Janusz Banasiak"
		"@type": {Person: true}
		cluster: "staff"
		mention_count: 56
		role: "Maintenance manager — Epstein properties"
		connections: {epstein: true, alfredo_rodriguez: true, juan_alessi: true}
		evidence: {}
		notes: "56 hits. Testified about property operations."
	}

	obama: {
		name: "Barack Obama"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 55
		role: "Former President"
		connections: {epstein: true, bill_clinton: true, trump: true}
		evidence: {}
		notes: "55 hits. Nature of mentions unclear — needs document review."
	}

	josh_harris: {
		name: "Josh Harris"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "financial"
		mention_count: 48
		role: "Apollo Global co-founder — WH ambassador consideration"
		connections: {epstein: true, leon_black: true, apollo: true}
		evidence: {}
		notes: "48 hits."
	}

	steve_bannon: {
		name: "Steve Bannon"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 40
		role: "Former WH strategist — text messages on iPhone 7"
		connections: {epstein: true, trump: true}
		evidence: {EFTA00027289: "text_message"}
		notes: "TEXT MESSAGES on iPhone 7."
	}

	bill_richardson: {
		name: "Bill Richardson"
		"@type": {Person: true, Allegations: true, Politician: true}
		cluster: "allegations"
		mention_count: 39
		role: "Former NM Governor — named in depositions"
		connections: {epstein: true, george_mitchell: true}
		evidence: {}
		notes: "39 hits. Deceased 2023."
	}

	marie_villafana: {
		name: "Marie Villafana"
		"@type": {Person: true, Prosecutor: true, GovernmentOfficial: true}
		cluster: "doj"
		mention_count: 24
		role: "AUSA who worked under Acosta on Epstein case"
		connections: {acosta: true, epstein: true}
		evidence: {}
		notes: "24 hits. Line prosecutor on original case."
	}

	michael_milken: {
		name: "Michael Milken"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "financial"
		mention_count: 26
		role: "Junk bond pioneer — Milken network"
		connections: {epstein: true, leon_black: true}
		evidence: {}
		notes: "26 hits. The 'Milken network' referenced in visualization."
	}

	martin_nowak: {
		name: "Martin Nowak"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 21
		role: "Harvard evolutionary biologist — received Epstein funding"
		connections: {epstein: true, harvard_university: true, larry_summers: true}
		evidence: {}
		notes: "21 hits. Program for Evolutionary Dynamics."
	}

	kevin_spacey: {
		name: "Kevin Spacey"
		"@type": {Person: true, Allegations: true}
		cluster: "allegations"
		mention_count: 455
		role: "Actor — photographed at Epstein properties"
		connections: {epstein: true, maxwell: true, bill_clinton: true}
		evidence: {}
		notes: "455 hits."
	}

	boris_nikolic: {
		name: "Boris Nikolic"
		"@type": {Person: true}
		cluster: "tech"
		mention_count: 142
		role: "Physician / Gates Foundation science advisor"
		connections: {epstein: true, bill_gates: true}
		evidence: {}
		notes: "142 hits. Named in Epstein's will as backup executor."
	}

	david_copperfield: {
		name: "David Copperfield"
		"@type": {Person: true, Allegations: true}
		cluster: "allegations"
		mention_count: 1000
		role: "Illusionist — named in documents"
		connections: {epstein: true}
		evidence: {EFTA00013505: true}
	}

	peter_mandelson: {
		name: "Peter Mandelson"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 994
		role: "Former UK Ambassador to US — resigned over Epstein payment allegations"
		connections: {epstein: true, maxwell: true, tony_blair: true}
		evidence: {}
		notes: "994 hits. Resigned from Labour Party after EFTA release."
	}

	bill_gates: {
		name: "Bill Gates"
		"@type": {Person: true}
		cluster: "tech"
		mention_count: 1000
		role: "Microsoft co-founder — meetings with Epstein documented"
		connections: {
			epstein: true
			boris_nikolic: true
			larry_summers: true
		}
		evidence: {}
		notes: "1000 hits. Met Epstein multiple times. Gates Foundation advisor Boris Nikolic named in will."
	}

	mort_zuckerman: {
		name: "Mort Zuckerman"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "media"
		mention_count: 197
		role: "Real estate / media mogul — NY Daily News, US News"
		connections: {epstein: true}
		evidence: {}
		notes: "197 hits."
	}

	juan_alessi: {
		name: "Juan Alessi"
		"@type": {Person: true, Witness: true}
		cluster: "staff"
		mention_count: 638
		role: "Former house manager — testified extensively"
		connections: {
			epstein: true
			maxwell: true
			alfredo_rodriguez: true
			janusz_banasiak: true
		}
		evidence: {}
		notes: "638 hits. Testified about household operations and visitors."
	}

	lawrence_krauss: {
		name: "Lawrence Krauss"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 713
		role: "Physicist — Origins Project, Epstein funding recipient"
		connections: {epstein: true, martin_nowak: true, stephen_hawking: true}
		evidence: {}
		notes: "713 hits. Resigned from ASU."
	}

	marvin_minsky: {
		name: "Marvin Minsky"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 1000
		role: "MIT AI pioneer — allegations in Virginia Giuffre deposition"
		connections: {epstein: true, virginia_giuffre: true}
		evidence: {}
		notes: "1000 hits. Deceased 2016. Named in Giuffre deposition."
	}

	stephen_hawking: {
		name: "Stephen Hawking"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 431
		role: "Physicist — attended Epstein events"
		connections: {epstein: true, lawrence_krauss: true}
		evidence: {}
		notes: "431 hits. Deceased 2018."
	}

	glenn_dubin: {
		name: "Glenn Dubin"
		"@type": {Person: true, Allegations: true, FinancialEnabler: true}
		cluster: "allegations"
		mention_count: 239
		role: "Highbridge Capital — allegations in victim statements"
		connections: {epstein: true, eva_dubin: true, highbridge_capital: true}
		evidence: {}
		notes: "239 hits."
	}

	andrew_farkas: {
		name: "Andrew Farkas"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "financial"
		mention_count: 1000
		role: "Real estate investor — Island Capital Group"
		connections: {epstein: true}
		evidence: {}
		notes: "1000 hits."
	}

	jeff_bezos: {
		name: "Jeff Bezos"
		"@type": {Person: true}
		cluster: "tech"
		mention_count: 1000
		role: "Amazon founder"
		connections: {epstein: true}
		evidence: {}
		notes: "1000 hits. Nature of mentions unclear."
	}

	melania_trump: {
		name: "Melania Trump"
		"@type": {Person: true}
		cluster: "political"
		mention_count: 278
		role: "Former/current First Lady"
		connections: {trump: true, epstein: true}
		connection_details: {
			epstein: {confidence: "low", notes: "Needs source: no registered document documents a direct relationship; the documented link runs through trump (Donald Trump). Maintainer decision 2026-12-10 (ticket 84)"}
		}
		evidence: {}
		notes: "278 hits."
	}

	larry_summers: {
		name: "Larry Summers"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 1000
		role: "Former Treasury Secretary / Harvard president"
		connections: {
			epstein: true
			bill_gates: true
			harvard_university: true
			martin_nowak: true
		}
		evidence: {}
		notes: "1000 hits. Flew on Epstein's plane."
	}

	sergey_brin: {
		name: "Sergey Brin"
		"@type": {Person: true}
		cluster: "tech"
		mention_count: 51
		role: "Google co-founder"
		connections: {epstein: true}
		evidence: {}
		notes: "51 hits."
	}

	naomi_campbell: {
		name: "Naomi Campbell"
		"@type": {Person: true}
		cluster: "media"
		mention_count: 86
		role: "Supermodel — social connections"
		connections: {epstein: true, maxwell: true}
		evidence: {}
		notes: "86 hits."
	}

	bill_barr: {
		name: "William Barr"
		aliases: ["William P. Barr"]
		"@type": {Person: true, GovernmentOfficial: true}
		cluster: "doj"
		mention_count: 1000
		role: "AG during Epstein death — father hired Epstein at Dalton"
		connections: {
			epstein: true
			trump: true
			geoffrey_berman: true
			donald_barr: true
			mcc_manhattan: true
		}
		connection_details: {
			donald_barr: {confidence: "medium", rel_type: "familial", evidence: {"HOC-barr-2025-08-18": "testimonial"}, notes: "Father; the deposition refers to the witness's father as headmaster of the Dalton School"}
		}
		evidence: {}
		notes: "1000 hits. AG when Epstein died in MCC."
	}

	george_mitchell: {
		name: "George Mitchell"
		"@type": {Person: true, Allegations: true, Politician: true}
		cluster: "allegations"
		mention_count: 518
		role: "Former Senate Majority Leader — named in depositions"
		connections: {epstein: true, bill_richardson: true}
		evidence: {}
	}

	ehud_barak: {
		name: "Ehud Barak"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 292
		role: "Former Israeli PM — photographed entering Epstein residence"
		connections: {epstein: true, maxwell: true}
		evidence: {}
	}

	steven_pinker: {
		name: "Steven Pinker"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 1000
		role: "Harvard cognitive scientist"
		connections: {
			epstein: true
			harvard_university: true
			martin_nowak: true
			lawrence_krauss: true
		}
		evidence: {}
	}

	seth_lloyd: {
		name: "Seth Lloyd"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 109
		role: "MIT quantum computing professor — received Epstein funding"
		connections: {epstein: true, marvin_minsky: true}
		evidence: {}
	}

	george_stephanopoulos: {
		name: "George Stephanopoulos"
		"@type": {Person: true}
		cluster: "media"
		mention_count: 518
		role: "ABC News anchor — attended Epstein dinner"
		connections: {epstein: true}
		evidence: {}
	}

	woody_allen: {
		name: "Woody Allen"
		"@type": {Person: true, Allegations: true}
		cluster: "allegations"
		mention_count: 562
		role: "Filmmaker"
		connections: {epstein: true}
		evidence: {}
	}

	richard_branson: {
		name: "Richard Branson"
		"@type": {Person: true}
		cluster: "tech"
		mention_count: 1000
		role: "Virgin Group founder — exchanged emails with Epstein"
		connections: {epstein: true}
		evidence: {}
	}

	peggy_siegal: {
		name: "Peggy Siegal"
		"@type": {Person: true}
		cluster: "media"
		mention_count: 190
		role: "Hollywood publicist — social connector"
		connections: {epstein: true, maxwell: true}
		evidence: {}
	}

	james_comey: {
		name: "James Comey"
		"@type": {Person: true, GovernmentOfficial: true}
		cluster: "doj"
		mention_count: 1000
		role: "Former FBI Director"
		connections: {epstein: true, robert_mueller: true}
		evidence: {}
	}

	steve_cohen: {
		name: "Steve Cohen"
		aliases: ["Steven A. Cohen"]
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "hedge_fund"
		mention_count: 746
		role: "Point72/SAC Capital — $10M to Honeycomb"
		connections: {epstein: true, honeycomb: true}
		evidence: {"DB-SDNY-0008151": "financial_record"}
	}

	elon_musk: {
		name: "Elon Musk"
		"@type": {Person: true}
		cluster: "tech"
		mention_count: 22
		role: "Tesla/SpaceX founder — 16+ emails with Epstein (2012-2013)"
		connections: {epstein: true}
		evidence: {}
		notes: "22 corpus hits. House Oversight Democrats released Sept 2025: 16+ emails (2012-2013), asked about 'wildest party' on island, Dec 2014 calendar entry re island visit. Now heads DOGE with access to Treasury, SSA, OPM systems."
	}

	sarah_ferguson: {
		name: "Sarah Ferguson"
		"@type": {Person: true}
		cluster: "allegations"
		mention_count: 395
		role: "Duchess of York — Epstein debt payment"
		connections: {prince_andrew: true, epstein: true, maxwell: true}
		evidence: {}
	}

	tom_pritzker: {
		name: "Tom Pritzker"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "financial"
		mention_count: 1000
		role: "Hyatt Hotels heir"
		connections: {epstein: true}
		evidence: {}
	}

	virginia_giuffre: {
		name: "Virginia Giuffre"
		aliases: ["Virginia Roberts Giuffre", "Virginia Roberts"]
		"@type": {Person: true, Victim: true}
		cluster: "victim"
		mention_count: 289
		role: "Key accuser — civil suits against Prince Andrew, Dershowitz"
		connections: {
			epstein: true
			maxwell: true
			prince_andrew: true
			dershowitz: true
			sigrid_mccawley: true
			brad_edwards: true
		}
		evidence: {}
		connection_details: {
			epstein:         {confidence: "high", rel_type: "alleged", evidence: {"FLIGHT-LOGS-N908JE": true}, notes: "Recruited at age 16 at Mar-a-Lago"}
			maxwell:         {confidence: "high", rel_type: "alleged", evidence: {"FLIGHT-LOGS-N908JE": true}, notes: "Alleged recruiter/groomer"}
			prince_andrew:   {confidence: "high", rel_type: "alleged", notes: "Civil suit settled for reported $12M. Photo evidence."}
			dershowitz:      {confidence: "medium", rel_type: "alleged", notes: "Mutual accusations. Giuffre alleged abuse; Dershowitz denied and counter-sued."}
			sigrid_mccawley: {confidence: "high", rel_type: "legal", notes: "Giuffre's attorney in multiple civil suits"}
			brad_edwards:    {confidence: "high", rel_type: "legal", notes: "Represented Giuffre and other victims. Author of 'Relentless Pursuit'."}
		}
		notes: "Also known as Virginia Roberts."
	}

	chelsea_clinton: {
		name: "Chelsea Clinton"
		"@type": {Person: true}
		cluster: "political"
		mention_count: 55
		role: "Bill Clinton's daughter"
		connections: {bill_clinton: true, maxwell: true}
		evidence: {}
		notes: "Maxwell attended Chelsea's 2010 wedding."
	}

	eva_dubin: {
		name: "Eva Dubin"
		aliases: ["Eva Andersson-Dubin"]
		"@type": {Person: true}
		cluster: "allegations"
		mention_count: 178
		role: "Glenn Dubin's wife — former Miss Sweden"
		connections: {glenn_dubin: true, epstein: true}
		evidence: {}
	}

	joichi_ito: {
		name: "Joi Ito"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 105
		role: "Former MIT Media Lab director — resigned over Epstein ties"
		connections: {epstein: true, reid_hoffman: true}
		evidence: {"DB-SDNY-0003972": "financial_record"}
	}

	casey_wasserman: {
		name: "Casey Wasserman"
		"@type": {Person: true}
		cluster: "media"
		mention_count: 1000
		role: "2028 LA Olympics committee president"
		connections: {epstein: true}
		evidence: {}
	}

	sarah_kellen: {
		name: "Sarah Kellen"
		"@type": {Person: true, CoreNetwork: true, Scheduler: true}
		cluster: "staff"
		mention_count: 395
		role: "Alleged recruiter/scheduler — named co-conspirator"
		connections: {
			epstein: true
			maxwell: true
			lesley_groff: true
			nadia_marcinkova: true
		}
		evidence: {}
	}

	reid_hoffman: {
		name: "Reid Hoffman"
		"@type": {Person: true}
		cluster: "paypal_mafia"
		mention_count: 540
		role: "LinkedIn founder — newsletter email to Epstein April 2014"
		connections: {epstein: true, peter_thiel: true, lesley_groff: true, joichi_ito: true}
		connection_details: {
			lesley_groff: {confidence: "low", notes: "Needs source: the meetings in the earlier role text are not in EFTA02731039, and no other registered document shows them. Maintainer decision 2026-12-12 (ticket 84)"}
		}
		evidence: {EFTA01925403: true}
	}

	howard_lutnick: {
		name: "Howard Lutnick"
		"@type": {Person: true, Politician: true, GovernmentOfficial: true}
		cluster: "cabinet"
		mention_count: 173
		role: "Commerce Secretary — Cantor Fitzgerald CEO"
		connections: {epstein: true, trump: true, cantor_fitzgerald: true}
		evidence: {EFTA00020515: true}
	}

	tony_blair: {
		name: "Tony Blair"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 1000
		role: "Former UK PM"
		connections: {epstein: true, peter_mandelson: true}
		evidence: {}
	}

	brett_ratner: {
		name: "Brett Ratner"
		"@type": {Person: true, Allegations: true}
		cluster: "media"
		mention_count: 211
		role: "Filmmaker — separate misconduct allegations"
		connections: {epstein: true}
		evidence: {}
	}

	nadia_marcinkova: {
		name: "Nadia Marcinkova"
		"@type": {Person: true, CoreNetwork: true}
		cluster: "core"
		mention_count: 151
		role: "Known associate — pilot, named co-conspirator"
		connections: {epstein: true, maxwell: true, sarah_kellen: true}
		evidence: {}
	}

	katie_couric: {
		name: "Katie Couric"
		"@type": {Person: true}
		cluster: "media"
		mention_count: 317
		role: "Journalist — attended Epstein dinner"
		connections: {epstein: true}
		evidence: {}
	}

	gordon_brown: {
		name: "Gordon Brown"
		"@type": {Person: true, Politician: true}
		cluster: "political"
		mention_count: 175
		role: "Former UK PM"
		connections: {epstein: true}
		evidence: {}
	}

	kathryn_ruemmler: {
		name: "Kathryn Ruemmler"
		aliases: ["Kathy Ruemmler"]
		"@type": {Person: true}
		cluster: "legal"
		mention_count: 38
		role: "Former White House Counsel — Goldman Sachs general counsel"
		connections: {epstein: true, goldman_sachs: true, obama: true}
		evidence: {}
	}

	adriana_ross: {
		name: "Adriana Ross"
		"@type": {Person: true}
		cluster: "staff"
		mention_count: 43
		role: "Epstein associate — named co-conspirator"
		connections: {epstein: true, maxwell: true}
		evidence: {}
	}

	emmy_taylor: {
		name: "Emmy Taylor"
		"@type": {Person: true}
		cluster: "staff"
		mention_count: 24
		role: "Maxwell's personal assistant"
		connections: {maxwell: true, epstein: true}
		evidence: {}
	}

	leon_botstein: {
		name: "Leon Botstein"
		"@type": {Person: true}
		cluster: "academia"
		mention_count: 931
		role: "Bard College president"
		connections: {epstein: true}
		evidence: {}
	}

	alberto_gonzales: {
		name: "Alberto Gonzales"
		aliases: ["Alberto R. Gonzales"]
		"@type": {Person: true, GovernmentOfficial: true}
		cluster: "doj"
		mention_count: 110
		role: "Former AG — preceded Acosta-era prosecution"
		connections: {epstein: true, acosta: true}
		evidence: {}
	}

	philippe_laffont: {
		name: "Philippe Laffont"
		"@type": {Person: true, FinancialEnabler: true}
		mention_count: 110
		cluster: "hedge_fund"
		role: "Coatue Management founder"
		connections: {epstein: true, coatue_management: true}
		evidence: {"DB-SDNY-0007748": "financial_record"}
		notes: "110 EFTA hits. Listed on DugganUSA visualization."
	}

	peter_thiel: {
		name: "Peter Thiel"
		"@type": {Person: true, FinancialEnabler: true}
		mention_count: 994
		cluster: "paypal_mafia"
		role: "Palantir/PayPal — $4.45M+ to Valar Ventures"
		connections: {epstein: true, reid_hoffman: true, valar_ventures: true}
		evidence: {"DB-SDNY-0004924": "financial_record"}
		notes: "994 EFTA hits. Direct emails with Epstein."
	}

	brock_pierce: {
		name: "Brock Pierce"
		"@type": {Person: true}
		mention_count: 1000
		cluster: "crypto"
		role: "Crypto entrepreneur"
		connections: {epstein: true, bart_stephens: true, blockchain_capital: true}
		evidence: {}
		notes: "1000+ EFTA hits."
	}

	adam_back: {
		name: "Adam Back"
		"@type": {Person: true}
		mention_count: 382
		cluster: "crypto"
		role: "Blockstream CEO"
		connections: {epstein: true, blockstream: true}
		evidence: {"DB-SDNY-0000478": "financial_record"}
		notes: "382 EFTA hits. Mostly OCR false positives on 'adam' + 'back' tokens."
	}

	bart_stephens: {
		name: "Bart Stephens"
		"@type": {Person: true}
		mention_count: 81
		cluster: "crypto"
		role: "Blockchain Capital co-founder"
		connections: {epstein: true, brock_pierce: true, blockchain_capital: true}
		evidence: {}
		notes: "81 EFTA hits. Mostly false positives on 'Deutsche Bart Trust Company'."
	}

	donald_barr: {
		name: "Donald Barr"
		"@type": {Person: true}
		mention_count: 564
		cluster: "family"
		role: "William Barr's father — hired Epstein at Dalton School 1973"
		connections: {bill_barr: true, dalton_school: true, epstein: true}
		connection_details: {
			dalton_school: {confidence: "medium", rel_type: "professional", evidence: {"HOC-barr-2025-08-18": "testimonial"}, notes: "Headmaster; named as such (as the witness's father) in the deposition of William Barr"}
		}
		evidence: {}
		notes: "564 EFTA hits. Hired Epstein to teach at Dalton despite no degree."
	}

	darren_indyke: {
		name:    "Darren Indyke"
		"@type": {Person: true, LegalProtection: true, FinancialEnabler: true}
		cluster: "legal"
		role:    "Epstein estate co-executor, personal lawyer"
		connections: {
			epstein:      true
			richard_kahn: true
		}
		evidence: {}
		notes: "Co-executor of Epstein estate. Named defendant in $35M class action settlement (Feb 2026). Structured bank accounts and cash withdrawals for Epstein. Closed-door House Oversight deposition Mar 19 2026: acknowledged $700K+ in repeated $7,500 cash withdrawals for Epstein; would not confirm or deny existence of Jane Doe 4 settlement; confirmed hard drives held by Epstein-hired private investigators."
	}

	richard_kahn: {
		name:    "Richard Kahn"
		"@type": {Person: true, FinancialEnabler: true}
		cluster: "financial"
		role:    "Epstein estate co-executor, accountant"
		connections: {
			epstein:       true
			darren_indyke: true
		}
		evidence: {}
		notes: "Co-executor of Epstein estate. Named defendant in $35M class action settlement (Feb 2026). Closed-door House Oversight deposition Mar 11 2026 (~7 hours): claims he saw no red flags in Epstein's spending."
	}

	pam_bondi: {
		name:    "Pam Bondi"
		aliases: ["Pamela Bondi", "Pamela J. Bondi", "Pamela Jo Bondi"]
		"@type": {Person: true, GovernmentOfficial: true, Politician: true}
		cluster: "cabinet"
		role:    "U.S. Attorney General (2025-Apr 2026), fired over Epstein files handling"
		connections: {
			epstein: true
		}
		evidence: {}
		notes: "Trump's first AG. Fired Apr 2 2026 after sustained pressure over DOJ's incomplete compliance with Epstein Files Transparency Act. Claimed in Feb 2025 Fox News interview that an Epstein client list was 'sitting on my desk' — DOJ later said no such list existed."
	}

	// ── Ticket 18: first promotion review (2026-12-09) ─────────────────
	// Promoted from .kb/candidates.cue by human review under ADR-004 as
	// amended by ADR-007/011 (public_basis "human_verified"). Each link is in
	// connection_details with the registered document that states it:
	// "medium" where the document states the relationship, "low" otherwise.
	// Page numbers are the transcript or report pages. Reverse links on the
	// existing entities are at the end of this block.

	paul_morris: {
		name:    "Paul Morris"
		"@type": {Person: true}
		cluster: "banking"
		role:    "Private banker for Epstein's accounts at JPMorgan, then at Deutsche Bank"
		connections: {epstein: true, jp_morgan: true, deutsche_bank: true}
		connection_details: {
			epstein:       {confidence: "medium", rel_type: "client", evidence: {"HOC-staley-2026-07-24": "testimonial"}, notes: "HOC-staley p.113: lead banker for Epstein's accounts"}
			jp_morgan:     {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.26: JPMC banker; in 2010 ranked Epstein among his largest clients"}
			deutsche_bank: {confidence: "medium", rel_type: "employer", evidence: {"HOC-kahn-2026-03-11": "testimonial", "SFC-wyden-report-2026-08-04": "documentary"}, notes: "HOC-kahn p.102: moved from JPMorgan to Deutsche Bank and brought Epstein's accounts over; SFC p.49: relationship manager at Deutsche Bank"}
		}
		evidence: {}
	}

	stewart_oldfield: {
		name:    "Stewart Oldfield"
		"@type": {Person: true}
		cluster: "banking"
		role:    "Deutsche Bank relationship manager for Epstein from 2016"
		connections: {deutsche_bank: true, epstein: true}
		connection_details: {
			deutsche_bank: {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.49: Epstein's relationship manager at Deutsche Bank by 2016"}
			epstein:       {confidence: "medium", rel_type: "client", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.49, p.51: Epstein's relationship manager"}
		}
		evidence: {}
	}

	harry_beller: {
		name:    "Harry Beller"
		"@type": {Person: true}
		cluster: "financial"
		role:    "Accountant in Epstein's office; held power of attorney over his JPMC accounts"
		connections: {epstein: true, richard_kahn: true, darren_indyke: true, jp_morgan: true}
		connection_details: {
			epstein:       {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.53: power of attorney over Epstein's JPMC accounts"}
			richard_kahn:  {confidence: "medium", rel_type: "professional", evidence: {"HOC-kahn-2026-03-11": "testimonial"}, notes: "HOC-kahn p.32: HBRK Associates (Harry Beller, Richard Kahn)"}
			darren_indyke: {confidence: "medium", rel_type: "professional", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.5: named with Indyke and Kahn as moving cash on Epstein's behalf"}
			jp_morgan:     {confidence: "medium", rel_type: "financial", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.15: among the Epstein associates with JPMC accounts"}
		}
		evidence: {}
	}

	mary_erdoes: {
		name:    "Mary Erdoes"
		"@type": {Person: true}
		cluster: "banking"
		role:    "JPMorgan executive who monitored decisions on Epstein's accounts"
		connections: {jp_morgan: true, epstein: true, jes_staley: true, leon_black: true}
		connection_details: {
			jp_morgan:  {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.23: high-profile JPMC executive"}
			epstein:    {confidence: "medium", rel_type: "professional", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.32: emails show regular contact with Epstein"}
			jes_staley: {confidence: "medium", rel_type: "professional", evidence: {"HOC-staley-2026-07-24": "testimonial"}, notes: "HOC-staley p.124: Staley expects he discussed Epstein's accounts with her"}
			leon_black: {confidence: "low", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.24: approved continued work with Epstein on projects for third-party clients, Black among them"}
		}
		evidence: {}
	}

	jamie_dimon: {
		name:    "Jamie Dimon"
		"@type": {Person: true}
		cluster: "banking"
		role:    "JPMorgan Chase CEO"
		connections: {jp_morgan: true, jes_staley: true}
		connection_details: {
			jp_morgan:  {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.16: CEO of JPMC"}
			jes_staley: {confidence: "medium", rel_type: "professional", evidence: {"HOC-staley-2026-07-24": "testimonial"}, notes: "HOC-staley p.111: Staley ultimately reported to Dimon"}
		}
		evidence: {}
	}

	john_duffy: {
		name:    "John Duffy"
		"@type": {Person: true}
		cluster: "banking"
		role:    "JPMorgan executive"
		connections: {jp_morgan: true, jes_staley: true, epstein: true}
		connection_details: {
			jp_morgan:  {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.24: JPMC executive"}
			jes_staley: {confidence: "low", evidence: {"HOC-staley-2026-07-24": "testimonial"}, notes: "HOC-staley p.122: both named in an internal JPMC note on Epstein's accounts"}
			epstein:    {confidence: "low", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.24: emailed about Epstein after the bank exited him"}
		}
		evidence: {}
	}

	larry_visoski: {
		name:    "Larry Visoski"
		"@type": {Person: true}
		cluster: "staff"
		role:    "Epstein's pilot"
		connections: {epstein: true}
		connection_details: {
			epstein: {confidence: "medium", rel_type: "employer", evidence: {"HOC-groff-2026-06-09": "testimonial"}, notes: "HOC-groff p.199: Groff identifies him as Epstein's pilot"}
		}
		evidence: {}
	}

	bella_klein: {
		name:    "Bella Klein"
		"@type": {Person: true}
		cluster: "staff"
		role:    "Worked in the accounting office at Epstein's townhouse"
		connections: {epstein: true, richard_kahn: true}
		connection_details: {
			epstein:      {confidence: "medium", rel_type: "employer", evidence: {"HOC-kahn-2026-03-11": "testimonial"}, notes: "HOC-kahn p.29, p.32: worked in the accounting room of Epstein's office"}
			richard_kahn: {confidence: "medium", rel_type: "professional", evidence: {"HOC-kahn-2026-03-11": "testimonial"}, notes: "HOC-kahn p.32: Kahn describes working with her in the accounting room"}
		}
		evidence: {}
	}

	cecile_de_jongh: {
		name:    "Cecile de Jongh"
		"@type": {Person: true}
		cluster: "staff"
		role:    "Office manager of Epstein's St. Thomas office"
		connections: {epstein: true, richard_kahn: true}
		connection_details: {
			epstein:      {confidence: "medium", rel_type: "employer", evidence: {"HOC-kahn-2026-03-11": "testimonial"}, notes: "HOC-kahn p.156: ran Epstein's Saint Thomas office"}
			richard_kahn: {confidence: "low", rel_type: "social", evidence: {"HOC-kahn-2026-03-11": "testimonial"}, notes: "HOC-kahn p.156: dinner during a visit"}
		}
		evidence: {}
	}

	eileen_alexanderson: {
		name:    "Eileen Alexanderson"
		"@type": {Person: true}
		cluster: "financial"
		role:    "Head of Leon Black's family office"
		connections: {leon_black: true, epstein: true}
		connection_details: {
			leon_black: {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.13: head of Black's family office"}
			epstein:    {confidence: "medium", rel_type: "professional", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.13: wrote to Epstein about a loan"}
		}
		evidence: {}
	}

	faith_kates: {
		name:    "Faith Kates"
		"@type": {Person: true}
		cluster: "unclassified"
		role:    "Next Modeling; a business acquaintance of Epstein per one witness"
		connections: {epstein: true}
		connection_details: {
			epstein: {confidence: "medium", rel_type: "professional", evidence: {"HOC-groff-2026-06-09": "testimonial"}, notes: "HOC-groff p.33, p.105: Groff understood Epstein to have a business relationship with her (Next Modeling); one witness only"}
		}
		evidence: {}
	}

	michael_wolff: {
		name:    "Michael Wolff"
		"@type": {Person: true}
		cluster: "media"
		role:    "Journalist"
		connections: {epstein: true}
		connection_details: {
			epstein:    {confidence: "medium", rel_type: "social", evidence: {"HOC-groff-2026-06-09": "testimonial", "HOC-band-2026-06-30": "testimonial"}, notes: "HOC-groff p.205: Groff says they were friends; HOC-band p.77 calls him the journalist"}
		}
		evidence: {}
	}

	sultan_ahmed_bin_sulayem: {
		name:    "Sultan Ahmed bin Sulayem"
		"@type": {Person: true}
		cluster: "unclassified"
		role:    "Emirati businessman"
		connections: {epstein: true, jp_morgan: true}
		connection_details: {
			epstein:   {confidence: "medium", rel_type: "social", evidence: {"HOC-groff-2026-06-09": "testimonial", "HOC-majority-report-2026-11-10": "documentary"}, notes: "HOC-groff p.204: Groff knew they knew each other; the majority report p.125 names him as an email recipient"}
			jp_morgan: {confidence: "medium", rel_type: "client", evidence: {"HOC-staley-2026-07-24": "testimonial"}, notes: "HOC-staley p.86: among the people Epstein referred to the bank"}
		}
		evidence: {}
	}

	// Reverse links, so each promoted entity has inbound connections
	// (validate.cue _orphanEntities). Details stay on the promoted side.
	epstein: connections: {
		paul_morris:              true
		stewart_oldfield:         true
		harry_beller:             true
		mary_erdoes:              true
		john_duffy:               true
		larry_visoski:            true
		bella_klein:              true
		cecile_de_jongh:          true
		eileen_alexanderson:      true
		faith_kates:              true
		michael_wolff:            true
		sultan_ahmed_bin_sulayem: true
	}
	jp_morgan: connections: {paul_morris: true, harry_beller: true, mary_erdoes: true, jamie_dimon: true, john_duffy: true, sultan_ahmed_bin_sulayem: true}
	deutsche_bank: connections: {paul_morris: true, stewart_oldfield: true}
	richard_kahn: connections: {harry_beller: true, bella_klein: true, cecile_de_jongh: true}
	darren_indyke: connections: {harry_beller: true}
	jes_staley: connections: {mary_erdoes: true, jamie_dimon: true, john_duffy: true}
	leon_black: connections: {mary_erdoes: true, eileen_alexanderson: true}

	// ── Ticket 51: promotion review, batch 2 (2026-12-10) ──────────────
	// Same rules as ticket 18: human review under ADR-004 as amended by
	// ADR-007/011/013, public_basis "human_verified". A link is "medium"
	// where a registered document states the relationship and "low"
	// otherwise. A link that no registered document backs yet is staged
	// (ADR-005): "low", no rel_type, no evidence. Entity `evidence` lists
	// registered EFTA documents that name the person; House Oversight and
	// Senate Finance evidence comes from their overlays.

	paul_barrett: {
		name:        "Paul Barrett"
		"@type":     {Person: true}
		cluster:     "banking"
		role:        "Former J.P. Morgan banker who met Epstein about business with Leon Black"
		connections: {epstein: true, jp_morgan: true, leon_black: true}
		connection_details: {
			epstein:    {confidence: "medium", rel_type: "professional", evidence: {"SFC-wyden-report-2026-08-04": "documentary", "EFTA02387413": "email"}, notes: "SFC p.42-43: met Epstein numerous times from 2014 in pursuit of business with Black; EFTA02387413: his email exchange with Epstein"}
			jp_morgan:  {confidence: "medium", rel_type: "employer", evidence: {"SFC-wyden-report-2026-08-04": "documentary", "EFTA02387413": "email"}, notes: "SFC p.42: former JPMC banker; EFTA02387413: signed as a J.P. Morgan Securities managing director"}
			leon_black: {confidence: "low", rel_type: "professional", evidence: {"SFC-wyden-report-2026-08-04": "documentary", "EFTA01922351": "email"}, notes: "SFC p.42-43: sought Black's business through Epstein; EFTA01922351 sets up a meeting with Black"}
		}
		evidence: {}
	}

	debra_black: {
		name:        "Debra Black"
		"@type":     {Person: true}
		cluster:     "family"
		role:        "Wife of Leon Black; a named payer on the Blacks' payments to Southern Trust"
		connections: {leon_black: true, southern_trust: true, bank_of_america: true}
		connection_details: {
			leon_black:      {confidence: "medium", rel_type: "familial", evidence: {"HOC-black-2026-06-26": "testimonial"}, notes: "HOC-black p.19: Black names her as his wife"}
			southern_trust:  {confidence: "medium", rel_type: "financial", evidence: {"EFTA00027019": "financial_record"}, notes: "EFTA00027019: transaction exhibit listing payments from Leon and Debra Black to Southern Trust Company, 2013-2015"}
			bank_of_america: {confidence: "low", rel_type: "client", evidence: {"SFC-wyden-report-2026-08-04": "documentary"}, notes: "SFC p.10 fn.14: among the holders of the Black accounts at Bank of America"}
		}
		evidence: {"EFTA00027019": "financial_record"}
	}

	vahe_stepanian: {
		name:        "Vahe Stepanian"
		"@type":     {Person: true}
		cluster:     "banking"
		role:        "Deutsche Bank Securities associate on the team covering Epstein's accounts"
		connections: {deutsche_bank: true, epstein: true, paul_morris: true}
		connection_details: {
			deutsche_bank: {confidence: "medium", rel_type: "employer", evidence: {"EFTA01344990": "documentary"}, notes: "EFTA01344990: named on the coverage team in a Deutsche Bank client deck"}
			epstein:       {confidence: "low", rel_type: "professional", evidence: {"EFTA01344990": "documentary", "SFC-wyden-report-2026-08-04": "documentary"}, notes: "EFTA01344990: on the bank's coverage team for the client; the deck does not name the client, SFC p.49 fn.174 identifies it as Epstein"}
			paul_morris:   {confidence: "low", notes: "Staged (ADR-005): no registered document states this link yet"}
		}
		evidence: {"EFTA01344990": "documentary"}
	}

	brice_gordon: {
		name:        "Brice Gordon"
		"@type":     {Person: true}
		cluster:     "staff"
		role:        "Took instructions from Richard Kahn about the islands (2018)"
		connections: {richard_kahn: true, epstein: true}
		connection_details: {
			richard_kahn: {confidence: "low", rel_type: "professional", evidence: {"EFTA02234771": "email"}, notes: "EFTA02234771: 2018 email in which Kahn asks him and a colleague to show visitors around the islands"}
			epstein:      {confidence: "low", notes: "Staged (ADR-005): no registered document states this link yet"}
		}
		evidence: {"EFTA02234771": "email"}
	}

	merwin_de_la_cruz: {
		name:        "Merwin de la Cruz"
		"@type":     {Person: true}
		cluster:     "staff"
		role:        "Property manager at 9 East 71st Street (HOC-kahn, first name only)"
		connections: {east_71st: true, epstein: true}
		connection_details: {
			east_71st: {confidence: "low", rel_type: "professional", evidence: {"HOC-kahn-2026-03-11": "testimonial"}, notes: "HOC-kahn p.148: Kahn calls 'Merwin' (first name only) the property manager for 9 East 71st Street"}
			epstein:   {confidence: "low", notes: "Staged (ADR-005): no registered document states this link yet"}
		}
		evidence: {"EFTA02223183": "email"}
	}

	tazia_smith: {
		name:        "Tazia Smith"
		"@type":     {Person: true}
		cluster:     "banking"
		role:        "Deutsche Bank banker on the team covering Epstein's accounts"
		connections: {deutsche_bank: true, epstein: true, paul_morris: true}
		connection_details: {
			deutsche_bank: {confidence: "medium", rel_type: "employer", evidence: {"EFTA01344990": "documentary"}, notes: "EFTA01344990: named on the coverage team in a Deutsche Bank client deck"}
			epstein:       {confidence: "low", rel_type: "professional", evidence: {"EFTA01344990": "documentary", "SFC-wyden-report-2026-08-04": "documentary"}, notes: "EFTA01344990: on the bank's coverage team for the client; the deck does not name the client, SFC p.49 fn.174 identifies it as Epstein"}
			paul_morris:   {confidence: "low", notes: "Staged (ADR-005): no registered document states this link yet"}
		}
		evidence: {"EFTA01344990": "documentary"}
	}

	david_mitchell: {
		name:        "David Mitchell"
		"@type":     {Person: true}
		cluster:     "financial"
		role:        "Businessman (Mitchell Holdings) through whom Epstein invested in AdFin"
		connections: {epstein: true, howard_lutnick: true}
		connection_details: {
			epstein:        {confidence: "medium", rel_type: "financial", evidence: {"HOC-kahn-2026-03-11": "testimonial", "EFTA01453014": "email"}, notes: "HOC-kahn p.150: Epstein invested in AdFin through his friend David Mitchell; EFTA01453014: 2014 emails from Mitchell Holdings with Epstein and Paul Morris, AdFin in the thread"}
			howard_lutnick: {confidence: "low", rel_type: "social", evidence: {"HOC-lutnick-2026-05-06": "testimonial"}, notes: "HOC-lutnick p.28: Lutnick describes him as the husband of a friend of his wife"}
		}
		evidence: {"EFTA01453014": "email"}
	}

	steve_hanson: {
		name:        "Steve Hanson"
		"@type":     {Person: true}
		cluster:     "unclassified"
		role:        "Restaurateur (B.R. Guest); named a successor executor in Epstein's will"
		connections: {epstein: true}
		connection_details: {
			epstein: {confidence: "medium", rel_type: "legal", evidence: {"EFTA01266268": "documentary", "EFTA01811747": "email"}, notes: "EFTA01266268: Epstein's will names Stephen Hanson a successor executor; EFTA01811747: 2010 email from the office of B.R. Guest's president to Lesley Groff asking after Epstein and arranging a visit"}
		}
		evidence: {"EFTA01266268": "documentary", "EFTA01811747": "email"}
	}

	richard_barnett: {
		name:        "Richard Barnett"
		"@type":     {Person: true}
		cluster:     "staff"
		role:        "Butler at Epstein's New York residence"
		connections: {epstein: true, maxwell: true, east_71st: true}
		connection_details: {
			epstein:   {confidence: "medium", rel_type: "employer", evidence: {"EFTA02731082": "documentary", "EFTA01326054": "documentary"}, notes: "EFTA01326054: listed as Epstein's butler in New York; also EFTA02731082"}
			maxwell:   {confidence: "medium", rel_type: "professional", evidence: {"EFTA02731082": "documentary"}, notes: "EFTA02731082"}
			east_71st: {confidence: "low", rel_type: "professional", evidence: {"EFTA01326054": "documentary"}, notes: "Inferred: EFTA01326054 lists him as butler in New York and gives the New York residence as 9 East 71st Street"}
		}
		evidence: {"EFTA01326054": "documentary"}
	}

	emad_hanna: {
		name:        "Emad Hanna"
		"@type":     {Person: true}
		cluster:     "staff"
		role:        "Project controller in Epstein's office"
		connections: {epstein: true, richard_kahn: true, darren_indyke: true, little_st_james: true}
		connection_details: {
			epstein:         {confidence: "medium", rel_type: "employer", evidence: {"HOC-majority-report-2026-11-10": "documentary"}, notes: "Majority report p.42: among Epstein's formal employees"}
			richard_kahn:    {confidence: "medium", rel_type: "professional", evidence: {"HOC-kahn-2026-03-11": "testimonial"}, notes: "HOC-kahn p.30, p.32: project controller who worked alongside Kahn in the accounting room"}
			darren_indyke:   {confidence: "medium", rel_type: "professional", evidence: {"HOC-indyke-2026-03-19": "testimonial"}, notes: "HOC-indyke p.93: worked in the same New York office as Indyke"}
			little_st_james: {confidence: "low", rel_type: "professional", evidence: {"HOC-indyke-2026-03-19": "testimonial"}, notes: "HOC-indyke p.94: purchasing for the island during construction"}
		}
		evidence: {}
	}

	bebe_avdiu: {
		name:        "Bebe Avdiu"
		"@type":     {Person: true}
		cluster:     "staff"
		role:        "Assistant to Darren Indyke; filled in for Epstein's assistants"
		connections: {darren_indyke: true, epstein: true, lesley_groff: true}
		connection_details: {
			darren_indyke: {confidence: "medium", rel_type: "employer", evidence: {"HOC-indyke-2026-03-19": "testimonial"}, notes: "HOC-indyke p.154: Indyke's assistant"}
			epstein:       {confidence: "low", rel_type: "professional", evidence: {"HOC-indyke-2026-03-19": "testimonial"}, notes: "HOC-indyke p.154: filled in when Epstein's assistants were unavailable"}
			lesley_groff:  {confidence: "low", rel_type: "professional", evidence: {"HOC-indyke-2026-03-19": "testimonial"}, notes: "HOC-indyke p.154: filled in for Groff"}
		}
		evidence: {}
	}

	ariane_de_rothschild: {
		name:        "Ariane de Rothschild"
		"@type":     {Person: true}
		cluster:     "financial"
		role:        "CEO of Edmond de Rothschild bank; a client of Epstein's"
		connections: {epstein: true, kathryn_ruemmler: true, rothschild_geneva: true}
		connection_details: {
			epstein:           {confidence: "medium", rel_type: "client", evidence: {"HOC-majority-report-2026-11-10": "documentary", "HOC-kahn-2026-03-11": "testimonial"}, notes: "Majority report p.78: a client of Epstein's for money-managing services; HOC-kahn p.46: Epstein did estate planning for her family"}
			kathryn_ruemmler:  {confidence: "medium", rel_type: "social", evidence: {"HOC-ruemmler-2026-07-15": "testimonial", "HOC-majority-report-2026-11-10": "documentary"}, notes: "HOC-ruemmler p.30: Ruemmler describes a personal relationship with her; majority report p.78 calls her their shared client"}
			rothschild_geneva: {confidence: "low", rel_type: "professional", evidence: {"HOC-majority-report-2026-11-10": "documentary"}, notes: "Majority report p.78: CEO of Edmond de Rothschild Bank; that this bank is the graph's Rothschild Geneva entity is inferred"}
		}
		evidence: {}
	}

	noam_chomsky: {
		name:        "Noam Chomsky"
		"@type":     {Person: true}
		cluster:     "academia"
		role:        "Described by Lesley Groff as a friend of Epstein's"
		connections: {epstein: true}
		connection_details: {
			epstein: {confidence: "medium", rel_type: "social", evidence: {"HOC-groff-2026-06-09": "testimonial", "EFTA02225716": "email"}, notes: "HOC-groff p.205: Groff calls him a friend of Epstein's; EFTA02225716: 2017 email arranging a meeting with Epstein"}
		}
		evidence: {"EFTA02225716": "email"}
	}

	jack_goldberger: {
		name:        "Jack Goldberger"
		"@type":     {Person: true}
		cluster:     "legal"
		role:        "Epstein's defence attorney in the Florida state case"
		connections: {epstein: true, alfredo_rodriguez: true}
		connection_details: {
			epstein:           {confidence: "medium", rel_type: "legal", evidence: {"HOC-majority-report-2026-11-10": "documentary", "EFTA00007097": "court_filing"}, notes: "Majority report p.51: Epstein's attorney; EFTA00007097: attorney for the defendant in State of Florida v. Epstein"}
			alfredo_rodriguez: {confidence: "low", rel_type: "legal", evidence: {"EFTA01326054": "documentary"}, notes: "EFTA01326054: contacted Rodriguez about legal representation, which Rodriguez declined"}
		}
		evidence: {"EFTA00007097": "court_filing", "EFTA01326054": "documentary"}
	}

	martin_weinberg: {
		name:        "Martin Weinberg"
		"@type":     {Person: true}
		cluster:     "legal"
		role:        "Defence attorney for Epstein in the 2019 federal case"
		connections: {epstein: true}
		connection_details: {
			epstein: {confidence: "medium", rel_type: "legal", evidence: {"HOC-ruemmler-2026-07-15": "testimonial", "EFTA00018441": "documentary"}, notes: "HOC-ruemmler p.72: one of Epstein's defence attorneys; EFTA00018441: defence lawyer in the 2019 case"}
		}
		evidence: {"EFTA00018441": "documentary"}
	}

	deepak_chopra: {
		name:        "Deepak Chopra"
		"@type":     {Person: true}
		cluster:     "unclassified"
		role:        "Named by Leon Black among Epstein's contacts"
		connections: {epstein: true}
		connection_details: {
			epstein: {confidence: "medium", rel_type: "social", evidence: {"HOC-black-2026-06-26": "testimonial"}, notes: "HOC-black p.11: Black names him among Epstein's network of relationships; one witness only"}
		}
		evidence: {}
	}

	// Reverse links for ticket 51 (validate.cue _orphanEntities). Details
	// stay on the promoted side.
	epstein: connections: {
		paul_barrett:         true
		vahe_stepanian:       true
		brice_gordon:         true
		merwin_de_la_cruz:    true
		tazia_smith:          true
		david_mitchell:       true
		steve_hanson:         true
		richard_barnett:      true
		emad_hanna:           true
		bebe_avdiu:           true
		ariane_de_rothschild: true
		noam_chomsky:         true
		jack_goldberger:      true
		martin_weinberg:      true
		deepak_chopra:        true
	}
	jp_morgan: connections:         {paul_barrett: true}
	leon_black: connections:        {paul_barrett: true, debra_black: true}
	southern_trust: connections:    {debra_black: true}
	bank_of_america: connections:   {debra_black: true}
	deutsche_bank: connections:     {vahe_stepanian: true, tazia_smith: true}
	paul_morris: connections:       {vahe_stepanian: true, tazia_smith: true}
	richard_kahn: connections:      {brice_gordon: true, emad_hanna: true}
	east_71st: connections:         {merwin_de_la_cruz: true, richard_barnett: true}
	howard_lutnick: connections:    {david_mitchell: true}
	maxwell: connections:           {richard_barnett: true}
	darren_indyke: connections:     {emad_hanna: true, bebe_avdiu: true}
	little_st_james: connections:   {emad_hanna: true}
	lesley_groff: connections:      {bebe_avdiu: true}
	kathryn_ruemmler: connections:  {ariane_de_rothschild: true}
	rothschild_geneva: connections: {ariane_de_rothschild: true}
	alfredo_rodriguez: connections: {jack_goldberger: true}
}
