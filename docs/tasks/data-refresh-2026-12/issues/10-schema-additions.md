# 10 — Schema additions

Type: task
Status: ready-for-agent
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
