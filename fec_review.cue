// HAND-CURATED
// Maintainer review decisions for the FEC sweep (SRC-026, ticket 77).
//
// scripts/fec_sweep.py reads this field (cue export -e fec_review) and never
// writes it. It is the only place an FEC review decision lives: fec_documents.cue
// and fec_ids.cue are rebuilt from the sweep's rules plus this file, so a rerun
// cannot undo a decision.
//
// accept / reject: per entity, row groups as `just fec --offline --inspect
// <entity>` prints them (name as filed, employer, occupation, state), named by
// the key in that output's first column: a sha256 prefix of those four
// fields. This file must never hold the fields themselves, nor any address,
// city or ZIP code. `rows` and `cycles` are the group's size and span when it
// was reviewed; the sweep warns when the data no longer matches.
//   accept: the group's rows enter the graph as they stand.
//   reject: the group's rows are not this person and never enter the graph.
// Groups in neither list follow the sweep's rules (auto-accept or review).
//
// candidate_ids: FEC candidate IDs recorded by hand, outside the Wikidata
// P1839 rule. The sweep writes them to fec_ids.cue as they stand, with the note.
package creeps

#FECGroupKey: =~"^[0-9a-f]{16}$"

#FECReviewGroup: {
	rows:   int & >0
	cycles: #Period
	reason: string
}

#FECAcceptReason: "employer or office named in the graph"

// contrary field: employer, occupation or middle initial; other state: a
// blank, retired or not-employed row filed from a state the person has no
// tie to in the graph.
#FECRejectReason: "namesake: contrary field on the row" | "namesake: other state, nothing corroborating" | "spouse named on the row"

fec_review: {
	accept: [string]: [#FECGroupKey]: #FECReviewGroup & {reason: #FECAcceptReason}
	reject: [string]: [#FECGroupKey]: #FECReviewGroup & {reason: #FECRejectReason}
	candidate_ids: [string]: {
		ids:  [#FECCandidateID, ...#FECCandidateID]
		note: string
	}
}

fec_review: candidate_ids: {
	bill_clinton: {
		ids:  ["P20000642"]
		note: "hand-checked against the FEC candidate master on 2026-12-12 (Wikidata has no P1839); maintainer decision, ticket 77"
	}
	george_mitchell: {
		ids:  ["S2ME00026"]
		note: "hand-checked against the FEC candidate master on 2026-12-12 (Wikidata has no P1839); maintainer decision, ticket 77"
	}
	obama: {
		ids:  ["P80003338", "S4IL00180"]
		note: "hand-checked against the FEC candidate master on 2026-12-12 (both are also Wikidata P1839 values); maintainer decision, ticket 77"
	}
}

// Decisions of 2026-12-12 (ticket 77).
fec_review: accept: {
	acosta: {
		"48caeec8b93e0ce6": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"b0683dd2535591d2": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
	}
	andrew_farkas: {
		"1131c366f95c3fdd": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"318fe82b301faff8": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"966580f3004429bd": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"22875c7c02416d5a": {rows: 2, cycles: "2006", reason: "employer or office named in the graph"}
		"face4615d96a3a02": {rows: 1, cycles: "2006", reason: "employer or office named in the graph"}
		"8d70ef139a205e32": {rows: 3, cycles: "2006-2008", reason: "employer or office named in the graph"}
		"7be55c2cebf6337b": {rows: 4, cycles: "2006-2010", reason: "employer or office named in the graph"}
		"13bfed1961a5ad75": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"635f023970b59939": {rows: 2, cycles: "2008", reason: "employer or office named in the graph"}
		"7e4d2564bd5ce3c4": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"bfe2d068b7d8ee4f": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"c4c614c36c71f2ca": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"dcdfe8c15d733ed6": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"4d290f72be3916e6": {rows: 5, cycles: "2008-2018", reason: "employer or office named in the graph"}
		"9c119432c2b112c0": {rows: 2, cycles: "2010", reason: "employer or office named in the graph"}
		"a3d04162d7cb1fe8": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
		"e75c311b445d010d": {rows: 2, cycles: "2010-2012", reason: "employer or office named in the graph"}
		"39f66d511e1b0977": {rows: 1, cycles: "2012", reason: "employer or office named in the graph"}
		"8a525e5cb867c267": {rows: 1, cycles: "2012", reason: "employer or office named in the graph"}
		"f7aa570ade81853b": {rows: 1, cycles: "2012", reason: "employer or office named in the graph"}
		"7d03ee67e51c6d29": {rows: 5, cycles: "2012-2014", reason: "employer or office named in the graph"}
		"3332cbefe0d1ad1a": {rows: 2, cycles: "2014", reason: "employer or office named in the graph"}
		"a7f2f152261b5ccf": {rows: 2, cycles: "2014", reason: "employer or office named in the graph"}
		"2b9d50e02c1af51a": {rows: 5, cycles: "2016", reason: "employer or office named in the graph"}
		"bdb6e9eec7e4e884": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"d7f949eb5f730f59": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"0ae8b0acb791c3aa": {rows: 1, cycles: "2018", reason: "employer or office named in the graph"}
		"953cf13948854805": {rows: 1, cycles: "2018", reason: "employer or office named in the graph"}
		"3b41ee4de6229973": {rows: 2, cycles: "2020", reason: "employer or office named in the graph"}
		"3f23af0bcb6fc85b": {rows: 1, cycles: "2020", reason: "employer or office named in the graph"}
		"4cc9096a540b2918": {rows: 1, cycles: "2020", reason: "employer or office named in the graph"}
	}
	bill_barr: {
		"c642e725deedb90a": {rows: 1, cycles: "1996", reason: "employer or office named in the graph"}
	}
	bill_clinton: {
		"041b5f99ef41c622": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"121da4acc32f095b": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"ba7303dd2fcc36b7": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"4a04d1c19a91e1cf": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"be25279eb1709956": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
	}
	bill_richardson: {
		"a88f7ea4a91aacec": {rows: 1, cycles: "1990", reason: "employer or office named in the graph"}
		"282c85e182434c93": {rows: 1, cycles: "1992", reason: "employer or office named in the graph"}
		"a693e0f30cd20403": {rows: 1, cycles: "1992", reason: "employer or office named in the graph"}
		"03e470d0c49d0ce6": {rows: 1, cycles: "1994", reason: "employer or office named in the graph"}
		"ada6f14efef39a5f": {rows: 1, cycles: "1994", reason: "employer or office named in the graph"}
		"481be578e8358f2f": {rows: 1, cycles: "1996", reason: "employer or office named in the graph"}
		"4c0d38d118abb1b2": {rows: 1, cycles: "1996", reason: "employer or office named in the graph"}
		"c0d4758a84a258bb": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"cb20dc9ff7e4df97": {rows: 2, cycles: "2008", reason: "employer or office named in the graph"}
		"f95a4f3874ee5c80": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
	}
	george_mitchell: {
		"7a6699f3136755cb": {rows: 1, cycles: "1992", reason: "employer or office named in the graph"}
		"eaf78f7ea24b5717": {rows: 1, cycles: "1994", reason: "employer or office named in the graph"}
		"16d650b51f954dda": {rows: 2, cycles: "2012", reason: "employer or office named in the graph"}
		"3593ecf229120718": {rows: 2, cycles: "2016", reason: "employer or office named in the graph"}
	}
	kushner: {
		"1024e6c47fb89fd3": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"479bcbfbcf518b23": {rows: 3, cycles: "2014", reason: "employer or office named in the graph"}
		"a67f8d039fc95df6": {rows: 3, cycles: "2014", reason: "employer or office named in the graph"}
		"68ef2d0e84e0a408": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
	}
	leon_black: {
		"1636618a9aacd947": {rows: 2, cycles: "2000", reason: "employer or office named in the graph"}
	}
	mort_zuckerman: {
		"99262db537baf116": {rows: 2, cycles: "2004", reason: "employer or office named in the graph"}
		"5c94631915989823": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
	}
	obama: {
		"e2de22e5c7c6e648": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"9dc5c785396f4970": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"a23ed571b66bfa9b": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
	}
	paul_cassell: {
		"98fa22e2850b86fe": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
	}
	steve_cohen: {
		"ca40845979d3680e": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"f0bfcd76016a1253": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"1768aa07acac510f": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"a436c357dd7bfc38": {rows: 2, cycles: "2008-2012", reason: "employer or office named in the graph"}
		"f56c8f41d3162c6c": {rows: 2, cycles: "2010-2012", reason: "employer or office named in the graph"}
	}
	trump: {
		"6815005f749235d1": {rows: 1, cycles: "1990", reason: "employer or office named in the graph"}
		"d1bfa9c478d0d532": {rows: 1, cycles: "1990", reason: "employer or office named in the graph"}
		"d438845c93dc3630": {rows: 1, cycles: "1990", reason: "employer or office named in the graph"}
		"d9e3f1090384c988": {rows: 1, cycles: "1990", reason: "employer or office named in the graph"}
		"dcac89f3158a12ad": {rows: 1, cycles: "1990", reason: "employer or office named in the graph"}
		"fe388813d93fbbfc": {rows: 6, cycles: "1990", reason: "employer or office named in the graph"}
		"fb2812fce7f074e4": {rows: 14, cycles: "1990-2000", reason: "employer or office named in the graph"}
		"ade4c54d307a96b9": {rows: 17, cycles: "1990-2002", reason: "employer or office named in the graph"}
		"af42cc703a839fcb": {rows: 51, cycles: "1990-2002", reason: "employer or office named in the graph"}
		"d73186e9065f1514": {rows: 18, cycles: "1990-2002", reason: "employer or office named in the graph"}
		"7b47bb8704ca22b2": {rows: 1, cycles: "1994", reason: "employer or office named in the graph"}
		"18d10ff0e67e51e5": {rows: 1, cycles: "1996", reason: "employer or office named in the graph"}
		"392c64677fd37660": {rows: 1, cycles: "1998", reason: "employer or office named in the graph"}
		"41ab4abf3b6ddd16": {rows: 2, cycles: "2002", reason: "employer or office named in the graph"}
		"7f614c6a361edd74": {rows: 5, cycles: "2002", reason: "employer or office named in the graph"}
		"81401c6c8e2d4c9d": {rows: 2, cycles: "2002", reason: "employer or office named in the graph"}
		"985c78577966db57": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"ccf2be996c65b59c": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"f22fca9ab8b36e54": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"fe831f431fb09fea": {rows: 1, cycles: "2002", reason: "employer or office named in the graph"}
		"3fac776e6609479f": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"4f35cbfc024c9f88": {rows: 4, cycles: "2004", reason: "employer or office named in the graph"}
		"894c47e99e627019": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"8f1fa23b82f18364": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"b2483d0360e3113e": {rows: 2, cycles: "2004", reason: "employer or office named in the graph"}
		"be5570c67c0eeeb4": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"ea1d8e6a044c4745": {rows: 1, cycles: "2004", reason: "employer or office named in the graph"}
		"ebd781567c7fac5d": {rows: 2, cycles: "2004", reason: "employer or office named in the graph"}
		"6068ab71c39754bb": {rows: 2, cycles: "2004-2006", reason: "employer or office named in the graph"}
		"b1daf34a1270c832": {rows: 7, cycles: "2004-2006", reason: "employer or office named in the graph"}
		"a42f0f7f3671949f": {rows: 4, cycles: "2004-2008", reason: "employer or office named in the graph"}
		"d288fb39590e63c7": {rows: 4, cycles: "2004-2014", reason: "employer or office named in the graph"}
		"9e74337a58db21d5": {rows: 12, cycles: "2004-2016", reason: "employer or office named in the graph"}
		"02e2502dafdc78c2": {rows: 1, cycles: "2006", reason: "employer or office named in the graph"}
		"28c733a91885a9f1": {rows: 2, cycles: "2006", reason: "employer or office named in the graph"}
		"5a7350436a8e36f2": {rows: 1, cycles: "2006", reason: "employer or office named in the graph"}
		"a96287735d47701d": {rows: 5, cycles: "2006", reason: "employer or office named in the graph"}
		"b24d51f7725b0de2": {rows: 1, cycles: "2006", reason: "employer or office named in the graph"}
		"bc1150d2fa33d5bf": {rows: 1, cycles: "2006", reason: "employer or office named in the graph"}
		"2ba58b724983e202": {rows: 5, cycles: "2006-2010", reason: "employer or office named in the graph"}
		"327ccb6115b1f500": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"9bd02e58a01b7adf": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"cf1dc75e8e379d2d": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"e4979510531c39ad": {rows: 1, cycles: "2008", reason: "employer or office named in the graph"}
		"71da6e90abc0562a": {rows: 2, cycles: "2008-2010", reason: "employer or office named in the graph"}
		"7af9667edc758a5f": {rows: 10, cycles: "2008-2016", reason: "employer or office named in the graph"}
		"32a20e24e9799082": {rows: 2, cycles: "2010", reason: "employer or office named in the graph"}
		"35e39e0eec697d5c": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
		"3bd9baeaf2357392": {rows: 3, cycles: "2010", reason: "employer or office named in the graph"}
		"402df5623216a5d8": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
		"5b8f165f14311d5a": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
		"fb9ebb85aac7aeb4": {rows: 1, cycles: "2010", reason: "employer or office named in the graph"}
		"796591c8bf982bd3": {rows: 1, cycles: "2012", reason: "employer or office named in the graph"}
		"e520bf010fdce60c": {rows: 2, cycles: "2012", reason: "employer or office named in the graph"}
		"e617eb76b2445667": {rows: 1, cycles: "2012", reason: "employer or office named in the graph"}
		"3b7d03b82d82b276": {rows: 3, cycles: "2012-2014", reason: "employer or office named in the graph"}
		"cf2cf3984aca305e": {rows: 3, cycles: "2012-2014", reason: "employer or office named in the graph"}
		"21bbc8f6d91a030d": {rows: 2, cycles: "2012-2016", reason: "employer or office named in the graph"}
		"8c774727a7a853c3": {rows: 2, cycles: "2012-2016", reason: "employer or office named in the graph"}
		"dc044c4b81c7b40b": {rows: 4, cycles: "2012-2016", reason: "employer or office named in the graph"}
		"087626dcf8c1cd47": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"101cd4428c7c0f2a": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"19cc752fca5cb2ee": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"1a3e4fe3b973cffb": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"1e5ed9186b49f7fe": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"22573db6418285f3": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"23a8f293768b2172": {rows: 2, cycles: "2014", reason: "employer or office named in the graph"}
		"2dfcdf8047ba89ae": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"5cd9f3091f55d3be": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"79dc7f3421b53803": {rows: 2, cycles: "2014", reason: "employer or office named in the graph"}
		"7a12d2bef8b6df90": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"7ad1a438f0be3dbe": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"9a0f6595812bcbd2": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"9dd16e6c2f80b1bf": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"b0a928b2dc1d963d": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"b943efef36d1001b": {rows: 2, cycles: "2014", reason: "employer or office named in the graph"}
		"e5f7853ccf78b006": {rows: 2, cycles: "2014", reason: "employer or office named in the graph"}
		"f480556c106d266f": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"f5ee7bb483bbf704": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"f9284fb5e25838ff": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"aad057b83dd27883": {rows: 3, cycles: "2020", reason: "employer or office named in the graph"}
	}
	wexner: {
		"36cf4493d6010a4e": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"3fc4e9e83e348359": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"b091b3cd909911a2": {rows: 1, cycles: "2014", reason: "employer or office named in the graph"}
		"f5a3851c9df9a8de": {rows: 2, cycles: "2014-2016", reason: "employer or office named in the graph"}
		"029e182c1650bd7c": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"15e482b778b78185": {rows: 2, cycles: "2016", reason: "employer or office named in the graph"}
		"1c7e44b1198430c2": {rows: 2, cycles: "2016", reason: "employer or office named in the graph"}
		"29fc70b16d46c6ab": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"30b1c73962cf8543": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"3e93ddab34cde465": {rows: 2, cycles: "2016", reason: "employer or office named in the graph"}
		"44e3d0490f0913bc": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"52acb6949503272e": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"8b8a68877de60331": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"e381fe7fb8e0d151": {rows: 2, cycles: "2016", reason: "employer or office named in the graph"}
		"ed45cffff321fed5": {rows: 1, cycles: "2016", reason: "employer or office named in the graph"}
		"e075337ce23c6b3d": {rows: 3, cycles: "2016-2018", reason: "employer or office named in the graph"}
		"ba4160d16bcca872": {rows: 4, cycles: "2016-2020", reason: "employer or office named in the graph"}
		"0a7a3733d5f30273": {rows: 1, cycles: "2018", reason: "employer or office named in the graph"}
		"517c00c745e37929": {rows: 2, cycles: "2018", reason: "employer or office named in the graph"}
		"9b482d0297e33f0f": {rows: 1, cycles: "2018", reason: "employer or office named in the graph"}
		"303e8b624e31881a": {rows: 2, cycles: "2020", reason: "employer or office named in the graph"}
		"c6f44e43a0c338ea": {rows: 1, cycles: "2020", reason: "employer or office named in the graph"}
		"ddfb60946a7cbb6b": {rows: 1, cycles: "2020", reason: "employer or office named in the graph"}
	}
}

fec_review: reject: {
	acosta: {
		"c081301b10157a82": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"f11841e4f3fdc4d5": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"e61884c5bea01806": {rows: 41, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"0ba3ba9a2a086c3d": {rows: 2, cycles: "2018", reason: "namesake: contrary field on the row"}
		"028f48dcf4f7a781": {rows: 11, cycles: "2020", reason: "namesake: contrary field on the row"}
		"320c988444499f73": {rows: 13, cycles: "2020", reason: "namesake: contrary field on the row"}
		"4f31294ae9ae4397": {rows: 11, cycles: "2020", reason: "namesake: contrary field on the row"}
		"7dc287cff5aafae4": {rows: 4, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	andrew_farkas: {
		"e327c1717eabe425": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"5e376f2114ba3c93": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"b55a6d34c9fab091": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"d47c654d99924953": {rows: 7, cycles: "2020", reason: "namesake: contrary field on the row"}
		"e23534f863765857": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"fa6682c77710a97e": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	bill_barr: {
		"4c7f0b3975040dbd": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"99d14e6f2bab452a": {rows: 3, cycles: "1996-2002", reason: "namesake: contrary field on the row"}
		"5282cbc4051bf976": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"a81ede870a06717a": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"c659f5b67b81d05d": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"d5a4654f477dbfdc": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"840d1d299354cdd4": {rows: 3, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"4b354b9cb574c0d0": {rows: 2, cycles: "2004-2012", reason: "namesake: contrary field on the row"}
		"249eaa6bdf81fc19": {rows: 2, cycles: "2006-2008", reason: "namesake: contrary field on the row"}
		"7aeee9e5c0bd436e": {rows: 2, cycles: "2006-2008", reason: "namesake: contrary field on the row"}
		"641dc963f1d2a263": {rows: 7, cycles: "2006-2012", reason: "namesake: contrary field on the row"}
		"226db1d99459adac": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"83a5490d3d48a8c3": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"9084bf2a0de1438c": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"9c17b2d0f100645d": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"b59033c930f5ec3e": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"b5b4665febe4b674": {rows: 3, cycles: "2008", reason: "namesake: contrary field on the row"}
		"2aff68afa5bfd311": {rows: 2, cycles: "2008-2010", reason: "namesake: contrary field on the row"}
		"a5adc92c63db488c": {rows: 6, cycles: "2008-2012", reason: "namesake: contrary field on the row"}
		"379210cdc63c6759": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"5b9e612eccd2d291": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"d8503a29f78d461f": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"e95bf6ab9a0d8082": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"b4c09b413f928b6f": {rows: 4, cycles: "2010-2014", reason: "namesake: contrary field on the row"}
		"03755793c1e25784": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"22652426efb9f48c": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"4d84a9d389bd83e7": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"7212f22341003aa7": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"c457a83d11a100e9": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"cb632736dfeb92e6": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"0991031de26537a6": {rows: 6, cycles: "2012-2018", reason: "namesake: contrary field on the row"}
		"da37eaf9e2088362": {rows: 2, cycles: "2014-2016", reason: "namesake: contrary field on the row"}
		"e5d867df5ef43dcb": {rows: 3, cycles: "2014-2016", reason: "namesake: contrary field on the row"}
		"2aa15341d065c14c": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"9d6497256159c667": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"08d09b6671f84ede": {rows: 21, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"1e0bd51fca40bbce": {rows: 4, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"3d151a1a7d614207": {rows: 3, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"c3464c209833b23f": {rows: 3, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"bfc297d2fc198c4b": {rows: 3, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"4785ac0fe62b9837": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"9aa3d0976b58a941": {rows: 12, cycles: "2018", reason: "namesake: contrary field on the row"}
		"b1f94f2aba2c863c": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"d883fcdc6e4e6fec": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"13a312545baf9077": {rows: 6, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"78d3bde17fc46e8c": {rows: 3, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"aee6e963a6ed356f": {rows: 2, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"b1ed5e8021863ebc": {rows: 17, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"bc438c2a2b4dc144": {rows: 4, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"022f720c17818bf5": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"09598a9cd224d519": {rows: 3, cycles: "2020", reason: "namesake: contrary field on the row"}
		"179843b4abd3714e": {rows: 9, cycles: "2020", reason: "namesake: contrary field on the row"}
		"5d58475ee962ab7d": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"aee0f54375a61900": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"c64cf785c7751df5": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"f2449d46ae8507bf": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	bill_clinton: {
		"f41c7117766be628": {rows: 2, cycles: "2006-2016", reason: "namesake: contrary field on the row"}
		"80b3c6d911d214a3": {rows: 22, cycles: "2008-2020", reason: "namesake: contrary field on the row"}
		"78f135411dc25497": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"9811fa627360b445": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"a4fe1c63ed4286b3": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"f35a78226dfe0863": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"25274aaeda1085b4": {rows: 1, cycles: "2016", reason: "namesake: other state, nothing corroborating"}
		"cf14b761c716eadc": {rows: 1, cycles: "2018", reason: "namesake: other state, nothing corroborating"}
		"e653e6032d62a702": {rows: 6, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"fc1f28fbbda92410": {rows: 8, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"041075832404d89b": {rows: 11, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"1caa2bec49d6e348": {rows: 3, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"9508a1cd14c2f437": {rows: 4, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
	}
	bill_richardson: {
		"019f9fe2147b028b": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"90b832aef70c4d41": {rows: 1, cycles: "1996", reason: "namesake: other state, nothing corroborating"}
		"d0b9033356162aa6": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"03d66d73b3f240bf": {rows: 10, cycles: "1998-2000", reason: "namesake: contrary field on the row"}
		"0e683288e6b74530": {rows: 4, cycles: "1998-2002", reason: "namesake: contrary field on the row"}
		"6002f762e76abeda": {rows: 4, cycles: "2000", reason: "namesake: contrary field on the row"}
		"fe3d86bc726de0a6": {rows: 2, cycles: "2000", reason: "namesake: contrary field on the row"}
		"3d4a4d7bc5efe014": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"4155b2c94a8899da": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"9eb2cbdfa857457c": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"ea328d858d31f876": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"1339eac20c188b6d": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"fe7779cea5b8eb73": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"6d28bd8c06360e0a": {rows: 3, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"b0b3f30d9cd092ec": {rows: 4, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"24ff7f8d3e09f3ee": {rows: 25, cycles: "2004-2018", reason: "namesake: contrary field on the row"}
		"0ca9012b6d1900ca": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"d29180b6722d484b": {rows: 2, cycles: "2008", reason: "namesake: contrary field on the row"}
		"e1ab60f513ab8ea0": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"5afd6fb4f554f267": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"90052878b52ddfb7": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"42d1199a6e37d989": {rows: 2, cycles: "2010-2012", reason: "namesake: contrary field on the row"}
		"19f75cde42b845e9": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"dd4335a1c2973d3a": {rows: 2, cycles: "2012", reason: "namesake: contrary field on the row"}
		"51d5799da9b9ba93": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"8637ce8ab2efebac": {rows: 3, cycles: "2014-2016", reason: "namesake: contrary field on the row"}
		"64ed090c6516cce8": {rows: 1, cycles: "2018", reason: "namesake: other state, nothing corroborating"}
		"07bc8f586e16d0e5": {rows: 1, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"133387ccf061d6f6": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"2ebc29aff9199f49": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"3fce3221b94c0b4b": {rows: 38, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"4b3461103f645f9c": {rows: 7, cycles: "2020", reason: "namesake: contrary field on the row"}
		"651054f3e63030dd": {rows: 1, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"6b388f6ba148d5fb": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"7aa0e3059783475a": {rows: 2, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"a9ffce35f66d3f83": {rows: 8, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	brad_edwards: {
		"06e38acf49f0b0c2": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"98e2ff4f313554b5": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"2558f84eff57da5d": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"0533c566d3b905af": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"b70aa81674eafa10": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"0bd0c10db85963d8": {rows: 4, cycles: "2004", reason: "namesake: contrary field on the row"}
		"3c220551d92bf66c": {rows: 3, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"83ca7a4e8f2018d4": {rows: 4, cycles: "2004-2008", reason: "namesake: contrary field on the row"}
		"454c63bcda516407": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"70b86caadb0ec0a3": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"bc556bacd20564db": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"c81a0df763d7ee3f": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"a84f066804f3b8a0": {rows: 2, cycles: "2008-2010", reason: "namesake: contrary field on the row"}
		"714c06d7aad6da3e": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"eb8e1723b9f72fa3": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"96d5b9b1c1514dfe": {rows: 7, cycles: "2010-2012", reason: "namesake: contrary field on the row"}
		"6a3132dedaafc801": {rows: 4, cycles: "2010-2016", reason: "namesake: contrary field on the row"}
		"9b34ae22cd4690f6": {rows: 2, cycles: "2012", reason: "namesake: contrary field on the row"}
		"0fb833ca236b940a": {rows: 3, cycles: "2012-2016", reason: "namesake: contrary field on the row"}
		"1817a0713f205e69": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"fb4441601e5bb29d": {rows: 2, cycles: "2014-2016", reason: "namesake: contrary field on the row"}
		"87afe3d6d4f8efee": {rows: 3, cycles: "2016", reason: "namesake: contrary field on the row"}
		"b7c1abb49819d20d": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"e0a16378d8fdc355": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"f946770490b4ebb9": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"07fb313470bdf343": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"482033019476b653": {rows: 2, cycles: "2018", reason: "namesake: contrary field on the row"}
		"6f4d96eef41d65c0": {rows: 5, cycles: "2020", reason: "namesake: contrary field on the row"}
		"b732288f4de4353e": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	epstein: {
		"3276d5dbd8e0bef0": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"7192e19a28ca68eb": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"b39b39717a8a0a5b": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"3dbeb76b7395cb1b": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"9b51a8882a92468a": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"b673ad0ad71aed51": {rows: 3, cycles: "2004-2008", reason: "namesake: contrary field on the row"}
		"1acfb209e061c801": {rows: 3, cycles: "2004-2018", reason: "namesake: contrary field on the row"}
		"0920fe37ab12f5ce": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"096bb28bd12e7612": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"1e6dd1c41eaa62a1": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"20c4680aff807577": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"3809114b9ff547af": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"9ba65ed0a095d11d": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"aefa39d11c768e84": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"b06ddcf1cb1a2d6e": {rows: 2, cycles: "2006-2008", reason: "namesake: contrary field on the row"}
		"2d33cf7f9f96d84c": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"53fc48ca50603844": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"595bb7985c392512": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"e112fd3b790ffb76": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"ee288c9f48a525e0": {rows: 2, cycles: "2008", reason: "namesake: contrary field on the row"}
		"f56b54096e752257": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"f8c8f207f31e9f13": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"8d58a5ebcb5e0415": {rows: 2, cycles: "2008-2010", reason: "namesake: contrary field on the row"}
		"2babb095abfa5bef": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"6bb67b0f74f72173": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"d4f73ee7e15a5a51": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"f3602648cf587063": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"f86de9931614d1ba": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"2563370ecfaaca2f": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"19b4b46a4d6724c1": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"2f631f816c0b790c": {rows: 4, cycles: "2016", reason: "namesake: contrary field on the row"}
		"3d070833793d92c6": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"4b7eb03dfb856182": {rows: 12, cycles: "2016", reason: "namesake: contrary field on the row"}
		"bef94b07234057bf": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"e26c103b4a4a0184": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"712ac02dd13753da": {rows: 26, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"c63dcbd8ccedaf91": {rows: 2, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"03481b951e03e5cf": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"06e618751931721a": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"1ada2237d212b822": {rows: 3, cycles: "2018", reason: "namesake: contrary field on the row"}
		"a1d5176eea14a28c": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"4cff7bcfb7dd3df8": {rows: 7, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"7213a7d792f073a5": {rows: 20, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"69858e2f361a037e": {rows: 4, cycles: "2020", reason: "namesake: contrary field on the row"}
		"9dc440ea1cd8ca54": {rows: 4, cycles: "2020", reason: "namesake: contrary field on the row"}
		"9e1ae1130a61643d": {rows: 3, cycles: "2020", reason: "namesake: contrary field on the row"}
		"d18fd1dc2b8bb969": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"e33254f6e0d1ebd5": {rows: 9, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	geoffrey_berman: {
		"3d1dce46d0d3714f": {rows: 2, cycles: "1998-2000", reason: "namesake: contrary field on the row"}
		"5a4469cf2fcf4d24": {rows: 2, cycles: "2002", reason: "namesake: contrary field on the row"}
		"5e15ae65c742e15e": {rows: 2, cycles: "2002", reason: "namesake: contrary field on the row"}
		"1af45210262a6945": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"05bd329bc8b96588": {rows: 3, cycles: "2006-2008", reason: "namesake: contrary field on the row"}
		"09b80c704c35ae85": {rows: 2, cycles: "2006-2012", reason: "namesake: contrary field on the row"}
		"15e3f1bce03b44a5": {rows: 2, cycles: "2008-2010", reason: "namesake: contrary field on the row"}
		"b70f233632952ec8": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"64bb0996c6157fbf": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"cacf3f3c32449c55": {rows: 3, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	george_mitchell: {
		"12d920767038b038": {rows: 1, cycles: "1990", reason: "namesake: contrary field on the row"}
		"132a497471518084": {rows: 2, cycles: "1990", reason: "namesake: contrary field on the row"}
		"5d7685e1984983ed": {rows: 1, cycles: "1990", reason: "namesake: contrary field on the row"}
		"5fe290111bf5cde1": {rows: 1, cycles: "1990", reason: "namesake: contrary field on the row"}
		"80fd3bc096b4d730": {rows: 1, cycles: "1990", reason: "namesake: contrary field on the row"}
		"e30161fa3eb0026b": {rows: 1, cycles: "1990", reason: "namesake: contrary field on the row"}
		"e8f10cd105887cf7": {rows: 1, cycles: "1990", reason: "namesake: contrary field on the row"}
		"6b0f3c150658cc43": {rows: 3, cycles: "1990-1992", reason: "namesake: contrary field on the row"}
		"9cde85be9d7ca6bd": {rows: 2, cycles: "1990-1992", reason: "namesake: contrary field on the row"}
		"a0c281ce8b162227": {rows: 3, cycles: "1990-1992", reason: "namesake: contrary field on the row"}
		"aeea7f9976206c27": {rows: 13, cycles: "1990-1996", reason: "namesake: contrary field on the row"}
		"4e7af854e0607aea": {rows: 22, cycles: "1990-1998", reason: "namesake: contrary field on the row"}
		"a68ad1edcfc7513d": {rows: 6, cycles: "1990-1998", reason: "namesake: contrary field on the row"}
		"e83f3745722e6d2e": {rows: 5, cycles: "1990-2000", reason: "namesake: contrary field on the row"}
		"cf5accbb70bc5e8d": {rows: 9, cycles: "1990-2002", reason: "namesake: contrary field on the row"}
		"27d5a0e542bba04d": {rows: 21, cycles: "1990-2012", reason: "namesake: contrary field on the row"}
		"067a9622c23decc6": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"0fe6e5f10603378a": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"3a6e9968dc760a22": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"5a176899e22a64cd": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"5d81a928aefcc2d3": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"6ff01b532ff7ad28": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"73a163bed4076eb4": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"bad6f65852fd37b1": {rows: 2, cycles: "1992", reason: "namesake: contrary field on the row"}
		"bf618301dd97f118": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"c91882ff4dbd751c": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"d1497466349cf723": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"e62804b08ab0eb1d": {rows: 1, cycles: "1992", reason: "namesake: contrary field on the row"}
		"8452676e20b9c076": {rows: 2, cycles: "1992-1994", reason: "namesake: contrary field on the row"}
		"cbc3686e55b409a6": {rows: 13, cycles: "1992-1996", reason: "namesake: contrary field on the row"}
		"31f13bed0e0dc9dd": {rows: 1, cycles: "1994", reason: "namesake: contrary field on the row"}
		"86f6f67ee1d59151": {rows: 2, cycles: "1994", reason: "namesake: contrary field on the row"}
		"91d073f626e7593b": {rows: 1, cycles: "1994", reason: "namesake: contrary field on the row"}
		"ab56f925264e1e4f": {rows: 2, cycles: "1994", reason: "namesake: contrary field on the row"}
		"c9c6595b25e497d1": {rows: 1, cycles: "1994", reason: "namesake: contrary field on the row"}
		"d6d2adc1526933f9": {rows: 1, cycles: "1994", reason: "namesake: contrary field on the row"}
		"c6f834b8bbfc0a69": {rows: 2, cycles: "1994-1996", reason: "namesake: contrary field on the row"}
		"e7bfcb327e03cc17": {rows: 2, cycles: "1994-1996", reason: "namesake: contrary field on the row"}
		"b576b854b1062b7d": {rows: 8, cycles: "1994-2000", reason: "namesake: contrary field on the row"}
		"11ce834ac212c853": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"7d96f05a4df679cb": {rows: 3, cycles: "1996", reason: "namesake: contrary field on the row"}
		"c90d912106013ab5": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"d5a5860f46188b3f": {rows: 5, cycles: "1996", reason: "namesake: contrary field on the row"}
		"e4340ab7cf76caa7": {rows: 3, cycles: "1996-1998", reason: "namesake: contrary field on the row"}
		"2edafadbb414a3cd": {rows: 3, cycles: "1996-2000", reason: "namesake: contrary field on the row"}
		"58c91ad231044bfe": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"76b0d9cae53c6e88": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"7b6075c44215811d": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"e13f726840211c84": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"f6d2467ee99284d4": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"7fe2f27717d0d7c9": {rows: 5, cycles: "1998-2000", reason: "namesake: contrary field on the row"}
		"2bf4b288510d1cc3": {rows: 3, cycles: "2000-2002", reason: "namesake: contrary field on the row"}
		"00885f1b3ea35aa1": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"277b120bb5033890": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"3e570888dd7fb138": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"7da5b6e1895fc372": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"880ef037f8c305b7": {rows: 2, cycles: "2002", reason: "namesake: contrary field on the row"}
		"bede6d154d4ac357": {rows: 2, cycles: "2002", reason: "namesake: contrary field on the row"}
		"bfd133b2c5ffb39d": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"f083b05466d19a46": {rows: 3, cycles: "2002", reason: "namesake: contrary field on the row"}
		"041e8815c7d11133": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"398cfc8dd17cda38": {rows: 5, cycles: "2004", reason: "namesake: contrary field on the row"}
		"471f1a18e4c4ebc2": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"a3643db23ec189e4": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"b71b7d43b4295215": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"de332711b18a97ac": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"eec61ce40b70c5de": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"3a52974c97e35043": {rows: 7, cycles: "2004-2008", reason: "namesake: contrary field on the row"}
		"19f26f2d826deb2c": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"34ec2a7501d481bc": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"65d1b9b6bbc564dc": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"9d7f073612e6c82f": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"ba11b28dc216988b": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"1716ddd0fea45f54": {rows: 6, cycles: "2006-2008", reason: "namesake: contrary field on the row"}
		"2d1a0c44b22777fe": {rows: 4, cycles: "2006-2010", reason: "namesake: contrary field on the row"}
		"3411ae36f563a322": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"667980ef53afff2c": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"e542791771019212": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"ff9ca6f969af50e1": {rows: 2, cycles: "2008", reason: "namesake: contrary field on the row"}
		"ffb66ba775e133e3": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"80f5545997b4f4e8": {rows: 3, cycles: "2008-2010", reason: "namesake: contrary field on the row"}
		"136e83af77d612e2": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"4cf994292be9307f": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"524ab300b3031ecd": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"73e724ff33adfb0e": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"891426b23454cabf": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"d78889797ef3bab7": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"debd043ff55e440d": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"ee73679a0f68c8c8": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"07647839721ca626": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"24520052fa2754f0": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"2a61c6a972c11d9f": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"33f280bf1af53729": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"357500899300bdd7": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"54157a3e31e46c7c": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"65558d72eaa77d3b": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"6796b803431af5de": {rows: 2, cycles: "2012", reason: "namesake: contrary field on the row"}
		"73850fd45ed677a8": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"b6f1b827761f7c9f": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"bca6ddedea09a499": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"c39e77cee8ae5930": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"d99d3fe8e472463b": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"f2553dd96beab29e": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"ed6ed28971f3e217": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"4628a55f805d2246": {rows: 5, cycles: "2016", reason: "namesake: contrary field on the row"}
		"90eaeaaadb660835": {rows: 19, cycles: "2016", reason: "namesake: contrary field on the row"}
		"b97f8951354630b8": {rows: 4, cycles: "2016", reason: "namesake: contrary field on the row"}
		"ec086ddb0c879c0d": {rows: 40, cycles: "2016", reason: "namesake: contrary field on the row"}
		"ec9c9fe890b17a74": {rows: 33, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"c9eeaa375a95a603": {rows: 36, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"f051a1bf3837b5fd": {rows: 44, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"57b6a59a3f7a5f0c": {rows: 11, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"0667e8481f4816f1": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"159dce0d112a0098": {rows: 3, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	howard_lutnick: {
		"9424406be24296b0": {rows: 1, cycles: "1996", reason: "spouse named on the row"}
	}
	james_comey: {
		"f2d202e06f008cb6": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"fec7106a8306643e": {rows: 13, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	josh_harris: {
		"65bf20fecbe1768b": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"8dddc9a48b85e12f": {rows: 3, cycles: "2008-2010", reason: "namesake: contrary field on the row"}
		"b1cd50caffe5aec2": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"c30a272b1f9e327d": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"241f765cb57e6748": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"eb35a6c54f99ef2e": {rows: 2, cycles: "2016", reason: "namesake: contrary field on the row"}
		"f92c6b187bcf4e51": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"2e9588b4a21a04a1": {rows: 2, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
	}
	ken_starr: {
		"80bd42a6a7614a9a": {rows: 1, cycles: "1994", reason: "namesake: contrary field on the row"}
		"3f16622c3f043353": {rows: 12, cycles: "1994-2002", reason: "namesake: contrary field on the row"}
		"fc248b3368291433": {rows: 7, cycles: "1994-2002", reason: "namesake: contrary field on the row"}
		"56c56566632c2fdb": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"6e6ffa034075c34f": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"7afffcf526e9a692": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"c1f73decf20f677e": {rows: 2, cycles: "1996", reason: "namesake: contrary field on the row"}
		"479b402e5f5e49a0": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"79cebf8e0397aeaa": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"6be2ec5db7a42776": {rows: 4, cycles: "1998-2002", reason: "namesake: contrary field on the row"}
		"0a817ba01ec3f66d": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"10883d53b3dc47d3": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"19ecb2eed137c4ff": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"30300e6d0944cf60": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"97207401ac7ce4a8": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"2ba614a809dad135": {rows: 2, cycles: "2000-2002", reason: "namesake: contrary field on the row"}
		"e2f81341ef4fe302": {rows: 3, cycles: "2000-2002", reason: "namesake: contrary field on the row"}
		"1fe7e58ffa8f73e1": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"831bd6ff796e571e": {rows: 2, cycles: "2002", reason: "namesake: contrary field on the row"}
		"d4523212cc35bb44": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"deee65d98efa77e6": {rows: 2, cycles: "2002", reason: "namesake: contrary field on the row"}
		"e26cef730e1dee59": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"e2783522f8fe043a": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"e3c55b87c1402694": {rows: 3, cycles: "2002", reason: "namesake: contrary field on the row"}
		"eccf9724f2181a1b": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"f1fb910165f4055d": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"ffbb2b5bca847c16": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"05bc0d2d1828061e": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"45bb28a77cb438a0": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"600e99ee094f2657": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"6aed17cc2852b886": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"71ffbaa7a34c2f00": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"a642d3df7d86dac3": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"ca2e994e2079a67a": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"f807d9945433f8fc": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"fba5fdf1f5f80878": {rows: 2, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"03c9c537f89820a8": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"30bc43faff416796": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"30c4bf86f7820291": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"764f7db588672b2b": {rows: 3, cycles: "2006", reason: "namesake: contrary field on the row"}
		"ada4057a303a186e": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"ba11fe8f6ecd155a": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"cc856d347acd8f5b": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"d223122d815ca570": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"e59c162539516bea": {rows: 2, cycles: "2006", reason: "namesake: contrary field on the row"}
		"480d3a313e7f7e14": {rows: 3, cycles: "2006-2008", reason: "namesake: contrary field on the row"}
		"84e0ea28c6062592": {rows: 3, cycles: "2006-2008", reason: "namesake: contrary field on the row"}
		"6a4a4e53b24c4381": {rows: 4, cycles: "2006-2010", reason: "namesake: contrary field on the row"}
		"02d030265a062f30": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"069b6905a621baa2": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"0e314442a4ed05f9": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"0ed8f5dd20342b67": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"8ba9d543a011f608": {rows: 2, cycles: "2008", reason: "namesake: contrary field on the row"}
		"8cda54d8785acad2": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"a357ff25921832db": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"a8b01a8116ddc196": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"c86fcf618f59a66f": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"df28348da75c05d3": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"f5c228bd6a61c344": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"ffffb963192acd68": {rows: 3, cycles: "2008", reason: "namesake: contrary field on the row"}
		"8117a397f5df8b91": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"dc501a933598f0c1": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"a9a2e90ed836b3e9": {rows: 51, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"84ce9210df56e305": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"9c14062947a13477": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	leon_black: {
		"413ae3d985abcf65": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"0e4b7a811124ed5c": {rows: 1, cycles: "1998", reason: "namesake: contrary field on the row"}
		"a72f22e6a30ccaf5": {rows: 1, cycles: "2012", reason: "spouse named on the row"}
		"4fc14dfd75f2487c": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	paul_cassell: {
		"ba1668764e4b2c7d": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"93322bf7f879f704": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"d9368231a386e7bd": {rows: 5, cycles: "2010-2012", reason: "namesake: contrary field on the row"}
		"33d75b7b2046a1fc": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"c478171e9a48f620": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
	}
	peter_thiel: {
		"30a56bd4d030a537": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
	}
	philippe_laffont: {
		"2be8d77dc4c64af6": {rows: 4, cycles: "2016", reason: "namesake: contrary field on the row"}
		"5662cae9a4cbc12d": {rows: 3, cycles: "2016", reason: "namesake: contrary field on the row"}
	}
	richard_kahn: {
		"d4b3f0788f378ece": {rows: 1, cycles: "1996", reason: "namesake: contrary field on the row"}
		"2a0f5918f3cca8bf": {rows: 4, cycles: "1998-2002", reason: "namesake: contrary field on the row"}
		"272dc38749d8c078": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"633270b4a5eaec2b": {rows: 3, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"f07006cf16c23af9": {rows: 43, cycles: "2004-2020", reason: "namesake: contrary field on the row"}
		"53a941a5ad475b5c": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"9b48413831c54486": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"1dc9a92a15eb8da9": {rows: 19, cycles: "2006-2016", reason: "namesake: contrary field on the row"}
		"116d86ce6490f16a": {rows: 9, cycles: "2006-2020", reason: "namesake: contrary field on the row"}
		"29b340791a57c645": {rows: 2, cycles: "2008", reason: "namesake: contrary field on the row"}
		"c366d39776a00495": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"e0c1c33501cb8627": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"edc75ec17c4178db": {rows: 15, cycles: "2008-2020", reason: "namesake: contrary field on the row"}
		"5e7d9d986bb8c24a": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"65b8764e0cff245d": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"fdfa483323309afc": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"e1ea74a7c18a49f6": {rows: 5, cycles: "2010-2014", reason: "namesake: contrary field on the row"}
		"763b33a9369b3828": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"aef4bc90aa382810": {rows: 3, cycles: "2012", reason: "namesake: contrary field on the row"}
		"e8be38ce08aeb516": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"84a40ad147739fc2": {rows: 6, cycles: "2012-2016", reason: "namesake: contrary field on the row"}
		"d9b2c82cfc2dde1c": {rows: 2, cycles: "2014", reason: "namesake: contrary field on the row"}
		"1588ed6268b70f13": {rows: 14, cycles: "2014-2020", reason: "namesake: contrary field on the row"}
		"140a0a7efc28dcb4": {rows: 2, cycles: "2016", reason: "namesake: contrary field on the row"}
		"dfb9443218243996": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"2dfa8232ca0ab8d9": {rows: 16, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"6fe19664b3b741e5": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"c951d43523799557": {rows: 2, cycles: "2018", reason: "namesake: contrary field on the row"}
		"f856cf6e1263dc28": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"5566be8738474e96": {rows: 3, cycles: "2020", reason: "namesake: contrary field on the row"}
		"5bfd94284cd52f2c": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"9f2b80f59aeed441": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"a0d90f8750dbf7f4": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"a25d9ac80c26da51": {rows: 8, cycles: "2020", reason: "namesake: contrary field on the row"}
		"a6c2c7f12e13575f": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"bdff934010a858bf": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"c5a34409de14211f": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"ee8718bc3de6dc08": {rows: 4, cycles: "2020", reason: "namesake: contrary field on the row"}
		"f3b35cc68bc5c6ef": {rows: 7, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	robert_mueller: {
		"00c453b631671d2c": {rows: 9, cycles: "1992-2000", reason: "namesake: contrary field on the row"}
		"2f5ec78c6a39e9bc": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"b9364d4c1dfb3062": {rows: 8, cycles: "2000", reason: "namesake: contrary field on the row"}
		"f8223bcf250e914a": {rows: 3, cycles: "2000", reason: "namesake: contrary field on the row"}
		"074390c446154621": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"702bbe0dcf370031": {rows: 1, cycles: "2002", reason: "namesake: contrary field on the row"}
		"045a39b9c00dda57": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"1053917cb00db5a1": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"45f2eb7736509aae": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"56b84f8dc4882eb4": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"73bc0d2ff88fd3d7": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"7871814f4b16946f": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"cc8740372c156c1a": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"ecf680a578e026bf": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"83ce3719ed9bda2d": {rows: 6, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"a4b770af64e86445": {rows: 7, cycles: "2008-2016", reason: "namesake: contrary field on the row"}
		"8ae4c3d664389b54": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"99dc69b4271faf42": {rows: 4, cycles: "2010-2014", reason: "namesake: contrary field on the row"}
		"c83d1f56e707b1f9": {rows: 2, cycles: "2012", reason: "namesake: contrary field on the row"}
		"d206b14039798aa5": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"2cc83a99f7311398": {rows: 75, cycles: "2012-2020", reason: "namesake: contrary field on the row"}
		"eac68076ad1f2a97": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"02dc2485838bbf26": {rows: 10, cycles: "2016", reason: "namesake: contrary field on the row"}
		"44b836afe6516cfd": {rows: 31, cycles: "2016", reason: "namesake: contrary field on the row"}
		"0c0f12ff614ea845": {rows: 18, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"d4778dfb8693ceda": {rows: 10, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"a3127647d1dd7b7e": {rows: 13, cycles: "2018", reason: "namesake: contrary field on the row"}
		"f945b60191279f34": {rows: 2, cycles: "2018", reason: "namesake: contrary field on the row"}
		"1e808abaca29bf9e": {rows: 21, cycles: "2020", reason: "namesake: contrary field on the row"}
		"caca237d94bf6889": {rows: 7, cycles: "2020", reason: "namesake: contrary field on the row"}
		"f4362f1f65d93451": {rows: 15, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	steve_cohen: {
		"5ef7e2e8dbb14126": {rows: 1, cycles: "2000", reason: "namesake: contrary field on the row"}
		"093ec17424908fed": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"52a519b63ee9d790": {rows: 2, cycles: "2004", reason: "namesake: contrary field on the row"}
		"75d6f173e6bc4cec": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"790be195539b5686": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"b38c8ca82f0d7831": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"c6c029bea57eeddc": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"d3bc527dd7dc9dbd": {rows: 1, cycles: "2004", reason: "namesake: contrary field on the row"}
		"ab3fc8a8a3ed404b": {rows: 2, cycles: "2004-2006", reason: "namesake: contrary field on the row"}
		"8edb70596990bdbc": {rows: 59, cycles: "2004-2020", reason: "namesake: contrary field on the row"}
		"100efb0166f4ad4e": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"15367bebf4651753": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"24516808a2217727": {rows: 1, cycles: "2006", reason: "namesake: contrary field on the row"}
		"ecd1874dafe7a2af": {rows: 2, cycles: "2006-2012", reason: "namesake: contrary field on the row"}
		"1361e738650485a6": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"1d3eb74edb8e9088": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"506417bf6683fb73": {rows: 1, cycles: "2008", reason: "namesake: contrary field on the row"}
		"17bee21ae0bffa1d": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"3bf5b2f45f2c10c5": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"576fd73ee19832b9": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"5b0fa576939f3ed6": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"5b89e38d0e8254c4": {rows: 2, cycles: "2010", reason: "namesake: contrary field on the row"}
		"82c5e5907a16c777": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"90fc99a8b730eef2": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"aafdb458960e246e": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"b55010ba4471d678": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"c5673353f59fd4cc": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"5087a4c11b375504": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"9d224fd243b6f46d": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"e2f76a05d6ec1be1": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"44b8385868cebd1f": {rows: 2, cycles: "2012-2014", reason: "namesake: contrary field on the row"}
		"a1ea3b3cd9413bd3": {rows: 6, cycles: "2012-2018", reason: "namesake: contrary field on the row"}
		"fa3c5da7aee06404": {rows: 2, cycles: "2012-2018", reason: "namesake: contrary field on the row"}
		"3ef9ade1c001949d": {rows: 2, cycles: "2012-2020", reason: "namesake: contrary field on the row"}
		"a556528cea54311a": {rows: 20, cycles: "2012-2020", reason: "namesake: contrary field on the row"}
		"ddbd3c2345aeb329": {rows: 2, cycles: "2012-2020", reason: "namesake: contrary field on the row"}
		"48c459a27bc8459a": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"91e839bdbf1886e2": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"c19023b38fc1e8d2": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"fe5a11dfe1ada264": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"48391f015c4f88aa": {rows: 3, cycles: "2014-2016", reason: "namesake: contrary field on the row"}
		"ea0362af2ce01344": {rows: 31, cycles: "2014-2016", reason: "namesake: contrary field on the row"}
		"01701584bc57d298": {rows: 15, cycles: "2014-2020", reason: "namesake: contrary field on the row"}
		"3a12cc038e8a16ac": {rows: 43, cycles: "2014-2020", reason: "namesake: contrary field on the row"}
		"284639838eba381a": {rows: 1, cycles: "2016", reason: "namesake: contrary field on the row"}
		"a4c8dbf9027ddcfa": {rows: 2, cycles: "2016", reason: "namesake: contrary field on the row"}
		"53f87a5961d30fe2": {rows: 19, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"e539e054543d2cb5": {rows: 2, cycles: "2016-2018", reason: "namesake: contrary field on the row"}
		"17c9a07cb49acfed": {rows: 4, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"25a9c95b5ef061ad": {rows: 28, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"756cbc7b8b0ef2c3": {rows: 7, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"96c639234e3911b0": {rows: 2, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"9bdc1a0fc1e4b01c": {rows: 2, cycles: "2016-2020", reason: "namesake: contrary field on the row"}
		"54e533a0860b34d4": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"68ea17a7a46ff851": {rows: 2, cycles: "2018", reason: "namesake: contrary field on the row"}
		"7c10c78fdd4bf686": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"9f9f892b11d1e278": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"ef72fa299cc4c354": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"88c2918080160e9b": {rows: 18, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"1bc7626807efc245": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"22396451cac7978a": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"335087a156187486": {rows: 6, cycles: "2020", reason: "namesake: contrary field on the row"}
		"5f273ff5001e0684": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"5f98a7a9ee939855": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"61ac7c95dce3ebe5": {rows: 20, cycles: "2020", reason: "namesake: contrary field on the row"}
		"650d9e780558cb15": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"730f842448e78d87": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"a6415dc1d72be171": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"bc5504b9bd11cd32": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"be7b599f05373467": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"e6b21f6b131db3af": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"f16dbefc8b34f330": {rows: 2, cycles: "2020", reason: "namesake: contrary field on the row"}
		"f501109605cbe4cd": {rows: 6, cycles: "2020", reason: "namesake: contrary field on the row"}
		"f59e916f3e5ed6fc": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"f86378909e7aea5a": {rows: 38, cycles: "2020", reason: "namesake: contrary field on the row"}
	}
	trump: {
		"10cbf347ada89cdc": {rows: 1, cycles: "1990", reason: "spouse named on the row"}
		"0eeaa1e4dfce7fbd": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"4a4363cea618841f": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"9b979fab0dfff614": {rows: 1, cycles: "2010", reason: "namesake: contrary field on the row"}
		"d55537bdea30a579": {rows: 1, cycles: "2012", reason: "namesake: contrary field on the row"}
		"67c95e3f1a00d436": {rows: 1, cycles: "2014", reason: "namesake: contrary field on the row"}
		"adeb88250250da65": {rows: 1, cycles: "2018", reason: "namesake: contrary field on the row"}
		"be6822a29a101c24": {rows: 22, cycles: "2018-2020", reason: "namesake: contrary field on the row"}
		"0125d49599cefffb": {rows: 3, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"1baf7452a6af7fa0": {rows: 1, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"1eb208b199ad7fd0": {rows: 16, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"3d5d3b2e0840d559": {rows: 1, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"96e4318cbdee9052": {rows: 8, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"b72581461c0929c1": {rows: 1, cycles: "2020", reason: "namesake: contrary field on the row"}
		"c52a47296541a2ca": {rows: 3, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"ce96de07d4307eb4": {rows: 1, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"cf55ee6c6fcc76a0": {rows: 6, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
		"d51c695d7b3c22eb": {rows: 2, cycles: "2020", reason: "namesake: other state, nothing corroborating"}
	}
}

// Every review key must name a defined entity, and a group cannot be both
// accepted and rejected.
_fecUnknownReviewKeys: [
	for sec in ["accept", "reject", "candidate_ids"] for id, _ in fec_review[sec] if entities[id] == _|_ {"\(sec).\(id)"},
] & []
_fecAcceptedAndRejected: [
	for id, g in fec_review.accept for k, _ in g if fec_review.reject[id][k] != _|_ {"\(id).\(k)"},
] & []

// fec_ids.cue must carry every hand-recorded candidate ID as recorded (one ID
// as a string, several as a list), so a stale or hand-edited overlay fails cue vet.
_fecHandIdsNotInOverlay: [
	for id, d in fec_review.candidate_ids
	let want = [if len(d.ids) == 1 {d.ids[0]}, d.ids][0]
	if entities[id].external_ids.fec_candidate == _|_ || (entities[id].external_ids.fec_candidate & want) == _|_ {id},
] & []
