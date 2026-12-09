# Data refresh — December 2026

Bring the graph up to date with sources released since the last enrichment (`1aab8dc`, 2026-04-25).

The deciding question is the **intake policy**: what earns a new `#Entity` vs. only an evidence citation vs. only an ID-overlay entry. The curated 132-entity model stays curated unless 03 decides otherwise.

| # | Ticket | Type | Status | Blocked by |
|---|--------|------|--------|-----------|
| 01 | [Refresh existing sweeps](issues/01-refresh-existing-sweeps.md) | task | ready-for-human | — |
| 02 | [Research new releases since 2026-04-25](issues/02-research-new-releases.md) | research | ready-for-agent | — |
| 03 | [Decide intake policy](issues/03-intake-policy-grilling.md) | grilling | ready-for-human | 01, 02 |
| 04 | [Spec + tickets](issues/04-spec-and-tickets.md) | task | needs-triage | 03 |
| 05 | [Implement tickets](issues/05-implement.md) | task | needs-triage | 04 |
| 06 | [Retro](issues/06-retro.md) | task | needs-triage | 05 |
| 07 | [Fix stale cue_version in .kb manifest](issues/07-kb-manifest-cue-version.md) | task | ready-for-agent | — |
