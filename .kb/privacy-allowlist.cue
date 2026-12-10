// Privacy allowlist — hashed candidates whose names a human approved for
// publication (ticket 39, ADR-011).
//
// scripts/privacy_scan.py fails on any name of a hashed or protected record in
// candidates.cue (resolved through the gitignored candidates.local.cue). A
// key_hash listed here is skipped. Store the key_hash and a one-line reason,
// never the name. Protected records (ADR-009) are never listed here.
//
// Each entry must be a committed hashed record, so a typo or a record that
// was since made plain (which no longer needs an entry) fails kb-vet.
package kb

import "list"

#PrivacyAllowlistEntry: {
	reason: string & !=""
}

privacyAllowlist: [#KeyHash]: #PrivacyAllowlistEntry

privacyAllowlist: {
	// The 9 CourtListener parties approved 2026-12-09 (ticket 25).
	"sha256:1d48b15b618fe31ac8f58e213e3f50593cf3bdf58c734b70bc836fb5c2236740": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:2808eabca877485eb674104fa70e4ca2c133f0099283c30d56b31402ebaa1053": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:3befd5ea333cd05440a709ebf5804cc570ea179eab4044b5e76e05cc2d0da825": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:7af57be11499b9e409d23127aff0e974bc587ec81bc99658c60bb09a42c051db": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:9d597523721b06a91399d036677d1c75eee68b9a0d3565186bbfd8d1e91ae1eb": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:a8fc0384e67727643368b7bd737bf4fa9830617b4fdd76615f76eb81a34b4a61": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:dc2737036e711ed0df988897af679d11db0a9188a9629cc3117fbba764c5c4ee": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:df5ec3c742627def41fcfe40c65bc0a42f065294693fdf5c07432afd432216d9": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	"sha256:f3b9235e467d469d1594c64a6e2c6033def3a2455b57d0765ce58b96e9e7d88d": {reason: "court party in a public record (ADR-011), approved 2026-12-09"}
	// 23 public figures or role holders named in Wikidata or hand-curated records (2026-12-10).
	// Two of them were promoted in ticket 51 (now plain records), so 21 remain.
	"sha256:0082b9500d651cce6422afe7417fdbb60c4e440880aa5cacd9c1231c2c4ab58b": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:065b45d1ed05d6500a1ce37be3a879fc3664fd371222c8308973b756c0000854": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:0abec443a0ae980b454e920dcef24fe7f1a429373cbe64feb61c7d6cc0ed35ce": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:0b4b436d9a7281f128c7dc1fbf5dc397da29f45547888db4004c5d069b867df2": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:1c79aa076dd2df3993dd8dddec7a31f7b2c4ef73a5a4105006b54075791d8617": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:21ed9a2abdd103f2caa992c0a7fd497b1e9699fb279c0cce32a8f79f514ccf8d": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:43312dc1bd557f201a320fcc8b56dbace023372867de3275ad03b0dfa07ea36a": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:449d0c9dde9c64b7f2fc66212cd14efbf5f6659bf08fe14d8a74687b45573bbf": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:517708861b83d245bf3efe15e84a033526cac5b809046d6ac2f87aad837d5434": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:7db83c56383bd70d49214dbaf7e93048ccfeb2bf6b626855714745b05316a100": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:8e76cb34cb4cf3def7966bb2ad2c434fde5f892fb329277d374f42e9900f7c20": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:97d71ef606a482db01b46ab4d032e483b4309ec0e0b1351443d2267d2ce05f6b": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:a5fd3d95d0c5a73201e6487df1f69b5cb826a62104e10e3e72f60a3fcfc72542": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:ac3097d465b433a84907496b0394d41af2a08ac066601c90aac4c436dff8db86": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:aee5f839da7fdcb00121cc1f774ed9dfb5c507ce51c053060bc5539e95ddfc39": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:c44f4bdc7abeb7494434a0ecadb8df031d56447441e67ac8411b5da8bccd5514": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:ccc0c88d6569a364a6d2e1ac5a7008eee00b6df53b436c8ce11d1793155b4f17": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:de3d2342043e123586513d8842859822de0efe4c4a2b223ea32151188a5c670b": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:e2754a4e18feb8b6a846a5cd50af0b9c193cad7b2c8bafde1cdc821e4790e1e5": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:ef496492da38c4964213a44bfb57defadfec2ea25532c0e0ee9a43c2d4ef16a3": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	"sha256:f396aacba8df355faf4a6ad5b38c0e03aee96fc5a72f64ae6462725c8f628a3a": {reason: "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10"}
	// 5 more public figures (EFTA citations in ticket 19; a ticket-36 test fixture), approved by the maintainer 2026-12-10.
	"sha256:0b837ca66e7a5e0dff4d71c27553b9fae1b3be6ae1b5483ee53994a1e0746953": {reason: "public figure or public role; named in a public record; approved 2026-12-10"}
	"sha256:39cd35c194cdda74b13880b7931c25b859daf84826c1d0daa570fba4359af7e8": {reason: "public figure or public role; named in a public record; approved 2026-12-10"}
	"sha256:5f40d1de4a9847485e3927f60a7476f522976e6a880e150493a28d7334657531": {reason: "public figure or public role; named in a public record; approved 2026-12-10"}
	"sha256:7f488697b848fa7ed524f31ec4344795650b04ab1941867e0b8c979c2d89547b": {reason: "public figure or public role; named in a public record; approved 2026-12-10"}
	"sha256:8c00b8387d3a759e518ff67c8c6a9e83351f3fc28ef0fc59b9b3075138900838": {reason: "public figure or public role; named in a public record; approved 2026-12-10"}
	// 3 spelling variants of public entities' names, rejected as duplicates in ticket 57; approved by the maintainer 2026-12-10.
	"sha256:ae783002a4d4ed0577c574d70f5f61a7296858fe2a94d21d64f6b22c5d508ccd": {reason: "spelling variant of a public entity's name; approved 2026-12-10"}
	"sha256:e387bbe451637c1c87b39cb1fdeb746640cd6b41a4fea475f7d52e8232aa6db0": {reason: "spelling variant of a public entity's name; approved 2026-12-10"}
	"sha256:e6bbd9d8a36fb82a4a9ff53f5de8b2326ca9777fbd39bdf1814c6fa6afe66b3e": {reason: "spelling variant of a public entity's name; approved 2026-12-10"}
}

// Every allowlisted hash names a committed hashed, unprotected record. Hard
// conflicts, so they fail even under `cue vet -c=false`.
_privacyAllowlistCheck: {
	for h, _ in privacyAllowlist {
		"\(h)": {
			_present: true & (candidates[h] != _|_)
			_hashed:  true & (candidates[h].key_hash != _|_)
			_unprotected: true & (candidates[h].excluded_class == _|_ ||
				!list.Contains(#ProtectedClasses, candidates[h].excluded_class))
		}
	}

	// Public figure approved 2026-12-10 (maintainer): a Russian PEP named in ticket 56's
	// naomi_campbell note (OpenSanctions archive).
	"sha256:f89498e6bbaa9d74185f339571d9ce0cfece6e833b6a02b4fe0f886fbc2b07c2": {reason: "politically exposed person (OpenSanctions PEP), public figure; approved 2026-12-10"}
}
