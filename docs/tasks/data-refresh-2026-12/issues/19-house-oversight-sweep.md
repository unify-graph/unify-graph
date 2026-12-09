# 19 — House Oversight sweep

Type: task
Status: ready-for-agent
Blocked by: 10, 11, 13

Spec: [spec.md](../spec.md)

## What

ADR-008, SRC-005. New `scripts/house_oversight_sweep.py`.

- Inputs:
  - 16 transcribed-interview PDFs (May–Nov 2026)
  - the 2026-11-10 majority report
  - the 2025 estate batches' load-file CSV (`HOUSE_OVERSIGHT_` Bates)
  - URLs are in `docs/new-releases-2026-12-research.md`. Discover new items through the sitemap/RSS; the WordPress REST API returns 401.
- `#Document` per item:
  - `doc_id`: the Bates ID where present, else `HOC-<witness-slug>-<yyyy-mm-dd>`
  - `doc_type`: `deposition` (transcripts) or `report`
  - `source`, `date`, URL
- Extract text to a gitignored cache only. Match entity names + aliases to fill `mentions` and the evidence overlay `house_oversight_evidence.cue` (strength `testimonial` for transcripts, `documentary` for the report).
- EFTA IDs cited in the majority report (71) become evidence citations to SRC-001 documents. Add stubs to `documents_generated.cue`.
- Never commit PDF text or long excerpts. Descriptions are one line.

## Done when

- Every Oversight item is a registered document; new evidence citations resolve
- Count of entities gaining a document recorded in Comments
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`
