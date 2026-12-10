# 76 — Cite a registered document on each connection

Type: task
Status: ready-for-agent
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
