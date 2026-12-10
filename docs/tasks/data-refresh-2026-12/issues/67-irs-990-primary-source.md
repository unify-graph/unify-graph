# 67 — IRS Form 990 as a primary source; ProPublica as internal lead

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

ProPublica Nonprofit Explorer (SRC-024) is useful for planning, but its Data Terms of Use forbid stand-alone republication, so its data is coming off the published site (maintainer decision 2026-12-10). The figures it serves come from IRS Form 990 filings and the IRS exempt-organisation business master file, which are public records. Decided 2026-12-10: use ProPublica only internally, as a lead, and cite the IRS filing itself for anything that enters the graph (ADR-009 lead pattern; ADR-010 facts, not expression).

Start after the change that removes `propublica_enriched.json` from the published site data has landed on main.

- **ProPublica as an internal lead.** `scripts/propublica_enrich.py` writes only to the gitignored shared cache (ticket 42), never to `site/data` or a tracked file. Document in `.kb/sources.cue` (SRC-024 role: lead, internal) and `docs/sources/README.md` how it is used: ranking which foundation and shell entities to examine, spotting gaps.
- **IRS 990 filings as a registered source.** Add a new source for the IRS's own public 990 data (find the current official distribution: e-filed returns and the exempt-organisation business master file; record URL, licence status and retrieval in `.kb/sources.cue` and `docs/sources/README.md`). Register a filing as a `#Document` keyed by EIN and tax period only when it backs something in the graph.
- **What may enter the graph, citing the IRS filing:** filed totals that support or correct existing `flows.cue` entries and foundation descriptions; grants to other organisations (Schedule I) as candidate connections or flows between existing entities. Every such item cites the registered IRS filing, never ProPublica.
- **People named in 990s** (officers, directors, trustees, key employees in Part VII): they enter only as candidates under the normal rules (two independent extractions, human review, excluded classes, hashed by default unless the source marks a public role). Do not promote anyone from a 990 alone.
- A sweep in the usual pattern (cache, offline mode, keep-existing, dry run) and tests on synthetic data. The privacy scan must stay at 0.

## Done when

- ProPublica data is used only internally and nothing derived from it is published
- At least the graph's foundation entities have their IRS 990 filings checked; any change to flows or descriptions cites a registered IRS filing
- 990-named people go through the candidate pipeline, not straight into the graph
- `just check` passes

## Comments

**2026-12-10.** Maintainer decisions: the IRS Form 990 Series Downloads (e-file XML) plus the EO BMF extract; licence basis "public disclosure records, facts only"; a registered return may back the filer's evidence and EIN, grant flows, corrections and low-confidence connections; 990-named people are always hashed.

- **SRC-025** (`.kb/sources.cue`, `docs/sources/README.md`): `scripts/irs990_sweep.py` range-reads only the returns it needs from the IRS batch ZIPs into the shared cache (`irs990/`) and writes `irs990_documents.cue`: one `IRS990-<EIN>-<YYYYMM>` `financial_record` per return (form, EIN, tax period, filed totals), `external_ids.ein` (new `#Entity` field), flows for grants to existing organisations, and connections at confidence low for grant recipients and for officers who are existing people. Exact name or alias matches only; grants to individuals are counted, never named. `--dry-run`, `--offline` (keeps the existing overlay when the cache misses a file), re-runs are no-ops.
- **Foundations checked** (recorded in the overlay header too): clinton_foundation, 5 returns (TY2018, 2020, 2022-2024); gratitude_america, 3 returns (TY2018, 2020, 2022), not on the current EO BMF; terramar, 1 return (TY2018, 990-EZ), not on the current EO BMF; couq_foundation, no IRS-confirmed EIN: the lead's EIN has no return in the IRS index 2019-2026 and is not on the EO BMF. The TY2021 returns of clinton_foundation and gratitude_america are in the IRS index but in no batch ZIP; clinton_foundation has no TY2019 e-filed return in the index. Pre-2018 returns are in no current IRS bulk distribution.
- **Graph changes:** 9 documents; officer connections at confidence low: terramar-maxwell, gratitude_america-richard_kahn, gratitude_america-darren_indyke, clinton_foundation-chelsea_clinton. Officer names are matched as candidate dedup matches them (with and without middle initials), so a 990 name is either connected to an entity or raised as a candidate, never neither. No Schedule I or 990-PF grant went to an existing organisation, so no flows. No existing flow involves these foundations, so nothing was corrected. Terramar's last e-filed return (TY2018) carries no final-return indicator; the "Dissolved after Maxwell's arrest" note in `organizations.cue` is left for a human.
- **People:** `scripts/candidate_sweep.py` reads the people in registered returns as source `doc:irs_990` (a feed and an extraction, value the smallest return ID). It never gives a public basis. First write: 42 new hashed candidates; 2 existing plain records gained a `doc:irs_990` value; 4 names matched entities and were dropped.
- **SRC-024** is role `lead` (new `#SourceRole` value, GLOSSARY): `propublica_enrich.py` writes only the shared cache (`propublica/`); `irs990_sweep.py` prints, for a foundation with no IRS-confirmed EIN, what the IRS records show under the lead's EIN, and writes nothing from it.
- Tests: `just irs990-test` (15, synthetic, no network), also in CI.

**2026-12-10, follow-ups.**
- A record that is plain on another basis now commits its `doc:irs_990` value hashed (`sha256(salt:doc:irs_990:<return ID>)`), so no committed record ties a named person to a 990 return (`hash_irs990_on_plain` in `candidate_sweep.py`).
- `bill_clinton` gains the alias "William Jefferson Clinton" (his legal name, as on the returns): the officer connection clinton_foundation-bill_clinton is staged at confidence low, and the 990-raised hashed candidate for that name is dropped.
- Terramar's note now gives what the IRS records show and calls the dissolution date unverified.
- The site reads each foundation's EIN from `external_ids.ein` instead of a hard-coded list (which held a non-entity).
- Candidate sweep re-run on 2026-12-10 for every record.

