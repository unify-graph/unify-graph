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
}
