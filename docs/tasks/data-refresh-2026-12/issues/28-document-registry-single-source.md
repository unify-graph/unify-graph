# 28 — Document registry single source

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Several sweeps now register `#Document` stubs in their own files (`documents_generated.cue`, `house_oversight_documents.cue`, `faa_documents.cue`, `grand_jury_documents.cue`, …), but `duggan_sweep.py` checks only `documents.cue` for IDs that are already registered. If DugganUSA later cites one of the 58 EFTA IDs that ticket 19 registered, the two stubs' `description`/`source` conflict and `cue vet` fails.

Add a shared helper (e.g. in `scripts/_match.py` or a new `scripts/_docs.py`) that loads every registered document ID via `cue export -e documents`. Make every generator skip or only add `mentions` for IDs another file owns. Add a test that runs two generators on an overlapping ID.

## Done when

- `just check` passes

## Comments

**2026-12-09** (agent, branch `ticket/28-document-registry`)

- New `scripts/_docs.py`. It reads `documents` per file with `cue export <file> -e documents` (every top-level `*.cue` that declares `documents:`). A file *owns* an ID when its entry sets any field other than `mentions`/`mirror`. `owned_elsewhere(<own file>)` gives the IDs another file owns, and `stub_or_mentions()` reduces a stub to `mentions` for those IDs. `conflicts()` lists scalar fields that two files set differently. `python3 scripts/_docs.py` prints owners per file; today: 0 IDs owned by more than one file, 0 conflicts.
- `duggan_sweep.py`: checks every other file, not just `documents.cue`, so the 58 Oversight EFTA stubs (and senate/grand-jury/CourtListener/FAA entries) get `mentions` only. ADR-010: `DESCRIPTION_MAX` 200 → 120. Online-mode descriptions are now the first non-empty line of the hit's document text (`content_preview`/`content`), cut at a word boundary, and only for `EFTA\d{8}` IDs. Offline mode keeps the generic description.
- `house_oversight_sweep.py`: the regex over its own previous output (`prev_efta`) and the merged `cue export -e documents` are replaced by `owned_elsewhere`/`owned_by`. Any item another file owns (HOC/Bates too, not only EFTA) is written as `mentions` only. Checked against the current file: the 58 full EFTA stubs are not owned elsewhere, and the 1 mentions-only ID is.
- `faa_registry.py`: writes `mentions` only for an FAA ID another file owns (none today). `doj_rescan_mirror.py`: `registered_efta()` uses `_docs.registered_ids(exclude={documents_mirror.cue})`. It gives the same 404 IDs as the old merged export.
- No generator exists for `grand_jury_documents.cue` or `senate_finance_documents.cue`, which are hand-curated. `courtlistener_ids.cue` says it was auto-generated, but no script in `scripts/` writes it. A case-insensitive search of `scripts/*.py` for `courtlistener` and `documents` found no other writer of a CUE `documents:` block. `discover.py`/`discover2.py` write `documents` into JSON only, `epstein_archive_sweep.py` only reads a count, and `generate_cue.py` writes entity files. All three files count as owners.
- Test: `scripts/test_docs.py` (`just docs-test`, now part of `just check` and the Forgejo check workflow). It runs an Oversight-style generator and `duggan_sweep`'s real builder/renderer on one overlapping EFTA ID in a temp dir, in both orders and on rerun, and checks that `cue vet` passes, there are no conflicts, there is one owner and both sides' mentions are merged. A negative control without the registry shows the description/doc_type/source conflict. It also checks the ADR-010 line cap and that the repo has no conflicts or double owners.
- Regeneration: `duggan_sweep.py --offline` reproduces `documents_generated.cue` byte for byte. The Oversight, FAA and doj-rescan generators were **not** rerun: their caches (`.cache/oversight`, `.cache/faa`, `.cache/doj-rescan`) are not present, and running them would need the network. Their equivalence was checked on the sets above instead.
- `just check`: 0 mismatches; docs-test 7/7.
- [UNCERTAIN] Whether DugganUSA's `content_preview` is always DOJ OCR text and never a DugganUSA summary. The API docs do not say. If it can be a summary, online mode should drop descriptions entirely.
- The `documents_generated.cue` header still says "hand-registered" for IDs owned elsewhere. Its wording was kept so the file stays byte-identical. Today both such IDs are in `documents.cue`.
