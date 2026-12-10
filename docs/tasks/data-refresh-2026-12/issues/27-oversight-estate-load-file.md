# 27 — Oversight estate load file

Type: task
Status: ready-for-agent
Blocked by: 19

Spec: [spec.md](../spec.md)

## What

Ticket 19 registered the Oversight transcripts, the majority report and the one Bates range the report cites (`HOUSE_OVERSIGHT_000400`). This ticket adds estate-batch items **only where the load-file metadata names a graph entity** (ADR-002; decided 2026-12-09). It does not register every Bates number.

- Input: `HOUSE_OVERSIGHT_009.csv` (2,897 rows, Bates 010477–033600). Source of record: the third-party gist (rev 34a3b70…), pinned by the file's sha256 `001bf8d91b8e571f15f203a2005faedb8efddc7c3e23cbc0086ba6228b9d4f64`; the official Drive copy was not compared (decided 2026-12-09). Record its URL, retrieval date and sha256 in the generated header (ADR-001). Cache it under gitignored `.cache/oversight/`.
- Extend `scripts/house_oversight_sweep.py` with a `--load-file PATH` mode:
  - match entity names and aliases via `_match.py` against Author, Email From/To/CC/BCC, Email Subject/Title, Document Title and Original Filename;
  - ignore Custodian/Source, which is Epstein on every row;
  - flip "Last, First" before matching.
- Print the matching rows for review (about 17 expected). The agent proposes the `KEEP` set with reasons; the human confirms it before merge. Register only the rows a human keeps, listed in a hand-maintained `KEEP` set in the script with a one-line reason each. Drop title-only hits such as template names and news headlines.
- Each kept row becomes a `#Document` in `house_oversight_documents.cue`:
  - `doc_id` = Bates Begin; `bates_range` = Begin–End; `source` = "House Oversight Committee, Epstein estate records (2025-11-12)";
  - `doc_type` = `email` or `unknown`, from Document Extension;
  - `date` when present; `mentions` = matched entities.
- Add evidence citations to `house_oversight_evidence.cue` only where an entity is an email party or the author (strength `email`, or `documentary` for authored files).
- Never commit email addresses, full filenames, subjects or text. Descriptions are one line, written by us.
- Out of scope: other batches' load files (ticket 34) and full-text matching of each row's OCR text (option C, not filed).

## Done when

- Kept rows are registered, and every new citation resolves (dangling evidence stays at 0)
- Comments record: rows matched, rows kept or dropped with reasons, entities gaining a document
- No email address or verbatim subject or filename from the CSV appears in a tracked file
- `python3 -I scripts/check_counts.py --fix` has been run
- `just check` passes

## Comments

**2026-12-09 decision (human):** option B (entity-named rows only, human-kept), gist pinned by sha256 as source of record, volume 009 only. Options and measurements: triage notes of the same date (not in the repo).
