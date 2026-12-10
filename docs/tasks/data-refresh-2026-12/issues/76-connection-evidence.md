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
