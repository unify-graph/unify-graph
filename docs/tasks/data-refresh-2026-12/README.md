# Data refresh — December 2026

Bring the graph up to date with sources released since the last enrichment (`1aab8dc`, 2026-04-25).

The deciding question is the **intake policy**: what earns a new `#Entity` vs. only an evidence citation vs. only an ID-overlay entry. 03 decided it (ADR-004..008); [spec.md](spec.md) turns that into tickets 08–25.

| # | Ticket | Type | Status | Blocked by |
|---|--------|------|--------|-----------|
| 01 | [Refresh existing sweeps](issues/01-refresh-existing-sweeps.md) | task | done | — |
| 02 | [Research new releases since 2026-04-25](issues/02-research-new-releases.md) | research | done | — |
| 03 | [Decide intake policy](issues/03-intake-policy-grilling.md) | grilling | done | — |
| 04 | [Spec + tickets](issues/04-spec-and-tickets.md) | task | done | — |
| 05 | [Implement tickets](issues/05-implement.md) | task | ready-for-human | 08–25 |
| 06 | [Retro](issues/06-retro.md) | task | needs-triage | 05 |
| 07 | [Fix stale cue_version in .kb manifest](issues/07-kb-manifest-cue-version.md) | task | done | — |
| 08 | [Merge source catalog](issues/08-merge-source-catalog.md) | task | done | — |
| 09 | [Source registry roles](issues/09-source-registry-roles.md) | task | done | 08 |
| 10 | [Schema additions](issues/10-schema-additions.md) | task | done | — |
| 11 | [Aliases and matching](issues/11-aliases-and-matching.md) | task | done | 10 |
| 12 | [Derived documented flag](issues/12-derived-documented-flag.md) | task | done | — |
| 13 | [DugganUSA document backfill](issues/13-duggan-document-backfill.md) | task | done | 10 |
| 14 | [Site undocumented filter](issues/14-site-undocumented-filter.md) | task | done | 12, 13 |
| 15 | [Candidate record](issues/15-candidate-record.md) | task | done | — |
| 16 | [Epstein Exposed v2 export](issues/16-exposed-v2-export.md) | task | done | 11 |
| 17 | [Candidate sweep](issues/17-candidate-sweep.md) | task | ready-for-agent | 11, 15, 16 |
| 18 | [First promotion review](issues/18-first-promotion-review.md) | task | ready-for-human | 12, 17 |
| 19 | [House Oversight sweep](issues/19-house-oversight-sweep.md) | task | done | 10, 11, 13 |
| 20 | [Grand jury transcript list](issues/20-grand-jury-transcript-list.md) | task | done | 10, 13 |
| 21 | [DOJ rescan mirror](issues/21-doj-rescan-mirror.md) | task | done | 09, 10, 13 |
| 22 | [FAA registry overlay](issues/22-faa-registry-overlay.md) | task | done | 09, 10 |
| 23 | [SEC EDGAR overlay](issues/23-sec-edgar-overlay.md) | task | done | 09, 10 |
| 24 | [Senate Finance citations](issues/24-senate-finance-citations.md) | task | done | 09, 10, 13 |
| 25 | [CourtListener re-sweep](issues/25-courtlistener-resweep.md) | task | ready-for-agent | 09, 13 |
| 26 | [Verify source licences](issues/26-verify-source-licences.md) | research | done | — |
| 27 | [Oversight estate load file](issues/27-oversight-estate-load-file.md) | task | needs-triage | 19 |
| 28 | [Document registry single source](issues/28-document-registry-single-source.md) | task | ready-for-agent | — |
| 29 | [Littlesis read review file](issues/29-littlesis-read-review-file.md) | task | ready-for-agent | — |
| 30 | [Review suggested aliases](issues/30-review-suggested-aliases.md) | task | ready-for-human | — |
| 31 | [Site filter recompute](issues/31-site-filter-recompute.md) | task | needs-triage | 14 |
| 32 | [Grand jury exhibits](issues/32-grand-jury-exhibits.md) | task | ready-for-agent | 20 |
