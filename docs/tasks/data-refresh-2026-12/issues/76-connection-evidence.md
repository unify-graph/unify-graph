# 76 — Cite a registered document on each connection

Type: task
Status: ready-for-human
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Every entity cites at least one registered document, but most connections do not: only a small share of `connection_details` entries carry their own `evidence`. A connection without a cited document is an assertion the graph cannot back.

- Measure first: add a report section (count and list) of connections with no evidence, next to `undocumented_entities`, and a site figure through `check_counts.py`.
- Propose citations: a script that, for each unevidenced connection A–B, finds registered documents whose `mentions` include both A and B, and writes candidate citations to a review file (not straight into the graph), ranked by document type (court filing, financial record, deposition over generic EFTA stubs).
- Apply only reviewed citations to `connection_details.<B>.evidence` (strength from the document type); keep `confidence` as is unless a reviewer raises it.
- Never invent a connection; this ticket only adds evidence to existing ones.

## Done when

- The report shows the unevidenced-connection count, and the site figure is checked
- A review file lists candidate citations per connection, with document ID and type
- Reviewed citations are applied; `just check` passes

## Comments

**2026-12-10:** Measure, propose and apply are in place. Nothing has been applied yet: every candidate is `pending`. Remaining step: a human reviews `connection_evidence_review.cue`, sets `decision` to `accept` or `reject`, then runs `just connection-evidence --apply`.

- **Unit.** A connection here is an unordered pair {A, B} where A lists B or B lists A. It counts as evidenced when the `connection_details` of either direction cite a registered document. The graph's 619 connections are directed links; 364 pairs remain once each pair is counted once.
- **Counts.**

  | | Pairs | Directed links |
  |---|---|---|
  | Total | 364 | 619 |
  | With evidence | 67 | 67 |
  | Unevidenced | 297 | 552 |

  Of the 297 unevidenced pairs, 228 have at least one candidate document, with 1120 candidates in all. The remaining 69 have none.
- **Best candidate doc_type per pair** (228 pairs): deposition 174, court_filing 26, financial_record 10, report 10, investment_record 6, flight_log 1, photograph 1. No pair is left with only EFTA stubs. Depositions dominate because the transcripts mention many entities. A deposition that mentions both entities does not necessarily state their relationship, so each candidate needs reading before it is accepted.
- **Report.** `report.unevidenced_connections` (`count`, `pairs`, `details` with entity_a, entity_b, bidirectional) and `report.summary.connection_pairs` / `unevidenced_connections` are in validate.cue. The new site and README figure ("N of the M connected pairs") is checked by `check_counts.py` (metrics `connection_pairs`, `unevidenced_connections`).
- **Review file.** It is `connection_evidence_review.cue` at the repo root (package `creeps`), not under `docs/tasks/`, because a `.cue` file there would add a second instance to `cue vet ./...` and `cue export ./...`. Ranking order:
  1. court_filing, financial_record, investment_record, deposition, report, fbi_report, grand_jury_transcript, grand_jury_exhibit
  2. flight_log, email, text_message, photograph, registry_record
  3. efta_release (DugganUSA stubs last), unknown

  Ties are broken by doc_id. Vet checks that every candidate resolves to a registered document with the same doc_type.
- **Apply.** `--apply` rebuilds `connection_evidence_applied` from accepted candidates only. validate.cue merges it into `connection_details.<B>.evidence`. Strength by doc_type:
  - deposition, grand_jury_transcript → testimonial
  - report, fbi_report, grand_jury_exhibit, registry_record, efta_release → documentary
  - investment_record → financial_record
  - unknown → unverified
  - court_filing, financial_record, flight_log, email, text_message and photograph keep their own name as the strength

  `--apply` never writes `confidence`. It writes only on a direction listed in `connections`; vet fails otherwise. It skips a document the detail already cites.
- **Tested.** `just connection-evidence-test` uses synthetic dicts and a temp copy of the package, where it accepts one candidate and runs apply: vet passes, the strength matches the doc_type, `confidence` is unchanged, and a second apply is a no-op. Running `just connection-evidence` twice leaves the file byte-identical, and `just connection-evidence --check` exits 0. `just check` passes.

**2026-12-10 (review batch 1):** The review file was refreshed against current data first (294 unevidenced pairs before this batch). Maintainer decisions applied:

- **Accepted** one document each on 11 pairs; `--apply` added 11 citations, evidence keys only (no `confidence` or connection change):

  | Connection | Document | Strength |
  |---|---|---|
  | acosta → epstein | HOC-majority-report-2026-11-10 | documentary |
  | bill_barr → epstein | HOC-majority-report-2026-11-10 | documentary |
  | bill_clinton → chelsea_clinton | IRS990-311580204-201812 | financial_record |
  | brad_edwards → epstein | HOC-bill-clinton-2026-02-27 | testimonial |
  | darren_indyke → richard_kahn | IRS990-660789697-201812 | financial_record |
  | dechert_llp → epstein | EFTA02730996 | financial_record |
  | dershowitz → epstein | HOC-groff-2026-06-09 | testimonial |
  | dershowitz → virginia_giuffre | HOC-ruemmler-2026-07-15 | testimonial |
  | east_71st → epstein | HOC-kahn-2026-03-11 | testimonial |
  | harvard_university → epstein | HOC-majority-report-2026-11-10 | documentary |
  | leon_black → apollo | EFTA02730996 | financial_record |

  The other candidates of these pairs stay pending. Unevidenced pairs: 283.
- **Rejected by decision** (all candidates, 8 in all): acosta–marie_villafana, bill_barr–mcc_manhattan, east_71st–wexner.
- **Left pending:** pairs with no cached text on their candidates, apollo–epstein (held for a connection review), and apollo–josh_harris, epstein–geoffrey_berman (held until their documents' types are fixed, ticket 84).
- **Tier-3 rule.** Reason: "co-mention only (tier-3 rule, 2026-12-10)". Where a pair's top candidate is a deposition and no candidate passage names both entities in a relationship (a roll call, a name list, unrelated adjacency, or the names never within 300 characters of each other), every candidate is rejected. The review file has no reason field, so the rule is recorded here. 59 pairs, 207 candidates:
  acosta|ken_starr, bill_clinton|harvey_weinstein, bill_richardson|george_mitchell, brad_edwards|jack_scarola, brad_edwards|virginia_giuffre, brunel|lolita_express, brunel|maxwell, casey_wasserman|epstein, casey_wasserman|maxwell, dalton_school|wexner, david_copperfield|epstein, dershowitz|ken_starr, dershowitz|laura_menninger, dershowitz|lolita_express, dershowitz|obama, dershowitz|sarah_kellen, dershowitz|trump, east_71st|maxwell, ehud_barak|peter_thiel, elon_musk|jeff_bezos, elon_musk|maxwell, elon_musk|peter_thiel, epstein|harvey_weinstein, epstein|james_comey, epstein|obama, epstein|peggy_siegal, epstein|robert_mueller, epstein|terramar, epstein|tony_blair, glenn_dubin|obama, glenn_dubin|virginia_giuffre, harvey_weinstein|maxwell, harvey_weinstein|obama, harvey_weinstein|trump, jack_scarola|maxwell, james_comey|robert_mueller, james_comey|trump, jeff_bezos|trump, jes_staley|obama, larry_summers|martin_nowak, larry_summers|maxwell, larry_summers|obama, little_st_james|prince_andrew, lolita_express|maxwell, lolita_express|prince_andrew, lolita_express|trump, mark_epstein|southern_trust, marvin_minsky|virginia_giuffre, maxwell|mc2_agency, maxwell|melania_trump, maxwell|naomi_campbell, maxwell|peter_mandelson, maxwell|sarah_ferguson, melania_trump|trump, obama|tom_pritzker, obama|trump, peter_thiel|reid_hoffman, prince_andrew|sarah_ferguson, southern_trust|wexner.
- Data problems found while reading the candidates are filed as ticket 84.

**2026-12-10 (review batch 2):** The review file was current (`--check` passed), so no refresh. Maintainer decisions on the rest of tier 1:

- **Accepted** one document each on 10 pairs; `--apply` added 10 citations, evidence keys only (no `confidence` or connection change):

  | Connection | Document | Strength |
  |---|---|---|
  | epstein → joichi_ito | HOC-majority-report-2026-11-10 | documentary |
  | epstein → lawrence_krauss | HOC-majority-report-2026-11-10 | documentary |
  | little_st_james → epstein | HOC-staley-2026-07-24 | testimonial |
  | epstein → maxwell | HOC-majority-report-2026-11-10 | documentary |
  | mcc_manhattan → epstein | HOC-majority-report-2026-11-10 | documentary |
  | seth_lloyd → epstein | HOC-majority-report-2026-11-10 | documentary |
  | epstein → wexner | HOC-kahn-2026-03-11 | testimonial |
  | zorro_ranch → epstein | HOC-kahn-2026-03-11 | testimonial |
  | harvard_university → martin_nowak | HOC-majority-report-2026-11-10 | documentary |
  | jes_staley → jp_morgan | HOC-majority-report-2026-11-10 | documentary |

  The other candidates of these pairs stay pending.
- **Rejected by decision** (all candidates, 30 in all): epstein–marie_villafana, epstein–nadia_marcinkova, epstein–reid_hoffman, harvard_university–wexner, lawrence_krauss–martin_nowak, lesley_groff–reid_hoffman, little_st_james–maxwell, maxwell–nadia_marcinkova, nadia_marcinkova–sarah_kellen.
- **Left pending:** pairs whose candidates have no cached text (epstein–juan_alessi, epstein–peter_thiel, epstein–philippe_laffont, epstein–rothschild_geneva, epstein–sigrid_mccawley, epstein–steve_cohen, epstein–valar_ventures, honeycomb–steve_cohen, maxwell–sigrid_mccawley, peter_thiel–valar_ventures, sigrid_mccawley–virginia_giuffre), and epstein–lesley_groff (held until EFTA02731039's doc_type is fixed, ticket 84).
- Review file after this batch: 21 accepted, 245 rejected, 855 pending candidates; 273 unevidenced pairs.

**2026-12-10 (review tier 2, batch 1):** The review file was current (`--check` passed), so no refresh. Maintainer decisions on the first 25 tier-2 pairs whose passages name a relationship or leave it unclear:

- **Accepted** one document each on 15 pairs; `--apply` added 15 citations, evidence keys only (no `confidence` or connection change):

  | Connection | Document | Strength |
  |---|---|---|
  | acosta → trump | HOC-hillary-clinton-2026-02-26 | testimonial |
  | alberto_gonzales → epstein | HOC-hillary-clinton-2026-02-26 | testimonial |
  | andrew_farkas → epstein | HOC-staley-2026-07-24 | testimonial |
  | bank_of_america → epstein | SFC-wyden-report-2026-08-04 | documentary |
  | barclays → jes_staley | HOC-majority-report-2026-11-10 | documentary |
  | bear_stearns → epstein | HOC-kahn-2026-03-11 | testimonial |
  | bill_barr → trump | HOC-barr-2025-08-18 | testimonial |
  | bill_clinton → epstein | HOC-bill-clinton-2026-02-27 | testimonial |
  | kevin_spacey → bill_clinton | HOC-bill-clinton-2026-02-27 | testimonial |
  | bill_clinton → maxwell | HOC-bill-clinton-2026-02-27 | testimonial |
  | bill_gates → boris_nikolic | HOC-gates-2026-06-10 | testimonial |
  | bill_gates → epstein | HOC-gates-2026-06-10 | testimonial |
  | bill_gates → larry_summers | HOC-gates-2026-06-10 | testimonial |
  | bill_richardson → epstein | HOC-black-2026-06-26 | testimonial |
  | boris_nikolic → epstein | HOC-gates-2026-06-10 | testimonial |

  The other candidates of these pairs stay pending.
- **Rejected, names only** (all candidates): barclays–epstein, bill_clinton–obama, bill_clinton–trump, bill_clinton–wexner, brett_ratner–epstein.
- **Rejected, passages contradict the edge** (all candidates): bill_barr–dalton_school, bill_clinton–little_st_james, bill_clinton–lolita_express, bill_gates–zorro_ranch. The connections themselves are for ticket 84's connection review; this ticket does not change them.
- Rejected by decision in this batch: 9 pairs, 50 candidates.
- **Left pending:** acosta–alberto_gonzales.
- Review file after this batch: 36 accepted, 295 rejected, 790 pending candidates; 258 unevidenced pairs.

**2026-12-12 (review tier 2, batch 2):** The review file was current (`--check` passed), so no refresh. Maintainer decisions on the next 30 tier-2 pairs, plus the pairs that gained a new pending candidate when the `HOC-waitt-2026-04-30` text was re-extracted (ticket 84):

- **Accepted** one document each on 20 pairs; `--apply` added 20 citations, evidence keys only (no `confidence` or connection change):

  | Connection | Document | Strength |
  |---|---|---|
  | brunel → epstein | HOC-majority-report-2026-11-10 | documentary |
  | brunel → mc2_agency | HOC-kahn-2026-03-11 | testimonial |
  | butterfly_trust → epstein | HOC-kahn-2026-03-11 | testimonial |
  | cantor_fitzgerald → howard_lutnick | HOC-lutnick-2026-05-06 | testimonial |
  | chelsea_clinton → maxwell | HOC-waitt-2026-04-30 | testimonial |
  | couq_foundation → epstein | HOC-kahn-2026-03-11 | testimonial |
  | dalton_school → epstein | HOC-black-2026-06-26 | testimonial |
  | darren_indyke → epstein | HOC-indyke-2026-03-19 | testimonial |
  | deutsche_bank → epstein | HOC-kahn-2026-03-11 | testimonial |
  | ehud_barak → epstein | HOC-black-2026-06-26 | testimonial |
  | eva_dubin → epstein | HOC-gates-2026-06-10 | testimonial |
  | epstein → financial_trust | SFC-wyden-report-2026-08-04 | documentary |
  | epstein → george_mitchell | HOC-black-2026-06-26 | testimonial |
  | epstein → glenn_dubin | HOC-kahn-2026-03-11 | testimonial |
  | epstein → gratitude_america | HOC-kahn-2026-03-11 | testimonial |
  | highbridge_capital → epstein | HOC-staley-2026-07-24 | testimonial |
  | epstein → howard_lutnick | HOC-lutnick-2026-05-06 | testimonial |
  | epstein → jes_staley | HOC-staley-2026-07-24 | testimonial |
  | epstein → jp_morgan | HOC-staley-2026-07-24 | testimonial |
  | kathryn_ruemmler → epstein | HOC-ruemmler-2026-07-15 | testimonial |

  The other candidates of these pairs stay pending. On epstein–glenn_dubin, the deposition passage describes a client relationship, while the pending Wyden report passage describes a personal one; the edge's rel_type is unchanged. On ehud_barak–epstein, the passage describes a friendship and the edge says professional; the rel_type is a maintainer call and is unchanged.
- **Rejected, names only** (all candidates): chelsea_clinton–epstein, deutsche_bank–jes_staley, ehud_barak–maxwell, elon_musk–trump, epstein–goldman_sachs, epstein–jack_scarola.
- **Rejected, passages contradict the edge** (all candidates): epstein–jeff_bezos. The connection itself is for ticket 84's connection review; this ticket does not change it.
- **Rejected, names only, new candidate only:** `HOC-waitt-2026-04-30` on bill_clinton–little_st_james, bill_clinton–trump, bill_clinton–wexner, bill_gates–zorro_ranch, epstein–terramar and little_st_james–maxwell. Their other candidates were already rejected.
- Rejected by decision in this batch: 13 pairs, 42 candidates.
- **Left pending:** elon_musk–epstein (the only passage naming both is a list of referrals to a bank), epstein–hsbc (no passage confirms or denies an account), epstein–josh_harris (a shared meeting, no stated relationship), and the new `HOC-waitt-2026-04-30` candidate on brunel–maxwell.
- Review file after this batch: 58 accepted, 334 rejected, 746 pending candidates; 234 unevidenced pairs.
