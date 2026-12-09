# 10 — Schema additions

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Schema changes from spec § Schema, in `vocab.cue`:

- `#Entity.aliases?: [...string]`
- `external_ids.faa?`, `external_ids.sec_cik?`
- `#Document.doc_type` gains `"report"`, `"grand_jury_transcript"` and `"registry_record"`
- `#Document.mirror?: {url?: string, snapshot?: string, sha256?: string, removed_from_origin?: bool}`
- `#DataSource` gains `"faa"`, `"sec_edgar"`, `"senate_finance"`, `"doj_rescan"`

Check that `scripts/ftm_export.py` and `scripts/toon_export.py` tolerate the new fields.

## Done when

- Fields exist; existing data still unifies; exports unchanged apart from the new optional fields (diff `site/data/*.json` sizes before/after)
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — agent

Implemented in `vocab.cue`:

- `#Entity.aliases?: [...string]`
- `#Entity.external_ids.faa?` (N-number) and `.sec_cik?`
- `#Document.doc_type` gains `"report"`, `"grand_jury_transcript"`, `"registry_record"`
- `#Document.mirror?: {url?, snapshot?, sha256?, removed_from_origin?: bool}`
- `#DataSource` gains `"faa"`, `"sec_edgar"`, `"senate_finance"`, `"doj_rescan"`

`cue fmt` also realigned the existing `doc_type`/`source`/`date` lines in `#Document` (whitespace only).

Verification:

- `mise exec -- cue vet ./...` passes; `.kb` passes `cue vet -c=false .`
- `mise exec -- ./build.sh` passes before and after. `site/data/*.json` are byte-identical (`cmp`), sizes unchanged:

| file | before | after |
|---|---:|---:|
| analysis.json | 162140 | 162140 |
| documents.json | 10085 | 10085 |
| entities.json | 140659 | 140659 |
| flows.json | 8381 | 8381 |
| graph.json | 223144 | 223144 |
| insights.json | 27137 | 27137 |
| propublica_enriched.json | 5755 | 5755 |
| report.json | 115120 | 115120 |
| wikidata_enriched.json | 111723 | 111723 |
| total | 804144 | 804144 |

- `scripts/ftm_export.py`: reads only known keys via `.get()`, so new fields are ignored. Full run OK (482 FtM entities); a synthetic entity/document with `aliases`, `external_ids.faa/sec_cik`, `mirror` and `doc_type: "grand_jury_transcript"` converts without error. It does not yet map `aliases` or the new IDs to FtM properties (possible follow-up).
- `scripts/toon_export.py`: reads `graph.json` only, so it never sees the new fields. Run OK (135 entities, 487 connections).
