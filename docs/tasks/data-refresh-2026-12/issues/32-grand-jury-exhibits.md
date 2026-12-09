# 32 — Grand jury exhibits (Data Set 6)

Type: task
Status: ready-for-agent
Blocked by: 20

Spec: [spec.md](../spec.md)

## What

Ticket 20 found grand jury exhibits (presentations, indictments) in DOJ Data Set 6 alongside the transcripts, but did not register them. Maintainer decision 2026-12-09: register them if needed. Add `"grand_jury_exhibit"` to `#Document.doc_type` in `vocab.cue` and register the exhibits in `grand_jury_documents.cue`, using the same method and sources as ticket 20 (Wayback copies of page 1, doj-rescan IDs, Epstein Exposed OCR; never get past or around the DOJ age check). Skip any exhibit already registered under another doc_type, and list it in Comments.

## Done when

- Exhibits registered or listed as unconfirmed
- `just check` passes
