# 27 — Oversight estate load file

Type: task
Status: done
Blocked by: 19

Spec: [spec.md](../spec.md)

## What

Ticket 19 registered the Oversight transcripts, the majority report and the one Bates range the report cites (`HOUSE_OVERSIGHT_000400`). This ticket adds estate-batch items **only where the load-file metadata names a graph entity** (ADR-002; decided 2026-12-09). It does not register every Bates number.

- Input: `HOUSE_OVERSIGHT_009.csv` (2,897 rows, Bates 010477–033600). Source of record: the third-party gist (blob 34a3b70… in the raw URL; gist revision b7ec2e8356ca…), pinned by the file's sha256 `001bf8d91b8e571f15f203a2005faedb8efddc7c3e23cbc0086ba6228b9d4f64`; the official Drive copy was not compared (decided 2026-12-09). Record its URL, retrieval date and sha256 in the generated header (ADR-001). Cache it under gitignored `.cache/oversight/`.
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

### 2026-12-09 — implemented (agent); KEEP set awaiting human confirmation

**The `KEEP` set below is the agent's proposal. A human must confirm or edit it (in `scripts/house_oversight_sweep.py`, then re-run the sweep and `python3 -I scripts/check_counts.py --fix`) before this branch merges.** Status stays `ready-for-agent` until then.

- `scripts/house_oversight_sweep.py` reads the load file on every run while `KEEP` is non-empty, so a plain `--offline` run never drops kept rows. It reads `.cache/oversight/HOUSE_OVERSIGHT_009.csv` (gitignored) and exits if the file is missing or its sha256 is not the pinned one. `--load-file PATH` reads it from PATH and prints every matched row (Bates, entity, column, KEEP/drop) for review. Output with and without the flag is identical.
- Provenance (ADR-001), in the header of `house_oversight_documents.cue`: gist URL, its only history revision `b7ec2e83…` (created 2025-11-13), the raw URL (blob `34a3b70e…`, the ID this ticket cited), retrieval date 2026-12-09 and sha256 `001bf8d9…`. These are what the GitHub gist API returned; the revision and the blob ID are different objects.
- Matching: exact name/alias matches via `_match.py` (the sweep's `match_text`, no fuzzy) on Author, Email From/To/CC/BCC, Email Subject/Title, Document Title and Original Filename. Custodian/Source is ignored. In the party columns, address parts are dropped before matching and "Last, First" is also tried as "First Last"; title columns are never flipped.
- Each kept row is a `#Document`: `doc_id` = Bates Begin, `bates_range` = Begin-End, `doc_type` `email` for msg/eml else `unknown`, `date` from Date Sent (emails) or Date Created, omitted when blank. Descriptions are generated from role, entity name, extension and year only.
- Evidence: `email` for an email party, `documentary` for the author. Title/filename-only matches go into `mentions` with no citation. No kept row has an entity as an email party, so all 6 new citations are `documentary`.
- Tests: `scripts/test_oversight_load_file.py` (synthetic fixtures), run by `just docs-test`. Seams: (a) rows + entities → (Bates, entity, column) hits: Custodian ignored, flip in party columns only, no match on an address; (b) kept rows → documents and evidence: doc_type, ISO date or none, bates_range, strengths; (c) a missing or mismatched CSV exits.

**Rows matched: 39** (2,897 rows read). 22 name only Epstein. The triage's "about 17" counted rows naming an entity other than Epstein, which is 17 here. Descriptions below are ours; no subject, title, filename or address from the CSV is reproduced.

| Bates | Entity | Column(s) | Ext, year | What it is (our words) | Proposal | Reason |
|---|---|---|---|---|---|---|
| 010715 | peggy_siegal | Filename | pdf, 2014 | newsletter by her | **keep** | her own publication in Epstein's files; mentions only |
| 012103 | virginia_giuffre | Filename (alias) | pdf, 2011 | court filing concerning her | **keep** | substantive legal record; mentions only |
| 013435 | epstein | Subject, Title | pdf, 2011 | saved news web page | drop | Epstein only (custodian of every row; ADR-002); news |
| 015028 | epstein | Subject, Title | pdf, 2017 | news article | drop | Epstein only; news headline |
| 015650 | dershowitz | Subject, Title | pdf, 2016 | filing in civil litigation | **keep** | names him as a party to a motion; mentions only |
| 019352 | epstein | Filename | pdf, none | one part of a multi-part set | drop | Epstein only |
| 019849 | peggy_siegal | Filename | docx, 2017 | newsletter by her (draft) | **keep** | as 010715; mentions only |
| 019864 | peggy_siegal | Filename | pdf, 2017 | same newsletter (final) | **keep** | as 010715; mentions only |
| 019871 | epstein | Email To | msg, 2018 | email to Epstein | drop | Epstein only |
| 023096 | epstein | Filename | doc, 2012 | draft about Epstein | drop | Epstein only |
| 023120 | lawrence_krauss | Author | docx, 2018 | document he authored | **keep** | author → `documentary` |
| 023121 | lawrence_krauss | Author | docx, 2018 | document he authored | **keep** | author → `documentary` |
| 023123 | lawrence_krauss | Author | docx, 2018 | document he authored | **keep** | author → `documentary` |
| 023627 | epstein | Email To | msg, 2016 | email to Epstein | drop | Epstein only |
| 024271 | blockchain_capital | Subject, Title, Filename | pdf, none | company presentation | **keep** | the company's own deck in Epstein's files; mentions only |
| 025797 | tom_pritzker | Author | doc, 2012 | document he authored | **keep** | author → `documentary` |
| 026582 | epstein | Filename | xlsx, 2013 | spreadsheet | drop | Epstein only |
| 026583 | epstein | Filename | jpg, none | image | drop | Epstein only |
| 026631 | epstein | Email To | msg, 2016 | email to Epstein | drop | Epstein only |
| 026632 | epstein | Email To | msg, 2016 | email to Epstein | drop | Epstein only |
| 026755 | epstein | Email To | msg, 2017 | email to Epstein | drop | Epstein only |
| 026794 | deutsche_bank | Subject, Title | pdf, 2015 | slide template | drop | template name, not about the bank |
| 026854 | darren_indyke | Author | pdf, none | document he authored | **keep** | author → `documentary` |
| 028801 | epstein | Subject, Filename | msg, 2019 | news digest email | drop | Epstein only; news headline |
| 029452 | peter_thiel | Filename | pdf, none | saved news article | drop | news headline |
| 029622 | epstein | Email To | msg, 2019 | email to Epstein | drop | Epstein only |
| 030333 | prince_andrew | Filename | pdf, 2015 | news clipping | drop | news headline |
| 030426 | epstein | Subject, Title, Filename | pdf, none | document about Epstein | drop | Epstein only |
| 030600 | maxwell, prince_andrew | Subject, Filename | msg, 2015 | email forwarding a news story | drop (**close call**) | the names come from a forwarded headline, not the parties; a human may keep it as mentions only |
| 031338 | epstein | Subject, Filename | msg, 2015 | news alert email | drop | Epstein only; news |
| 031412 | epstein | Email From | msg, 2011 | email from Epstein | drop | Epstein only |
| 031422 | epstein | Subject, Filename | msg, 2015 | news alert email | drop | Epstein only; news |
| 031533 | ken_starr | Author ("Last, First") | docx, 2016 | document he authored | **keep** | author → `documentary` |
| 031747 | epstein | Email To | msg, 2015 | email to Epstein | drop | Epstein only |
| 032735 | trump | Filename | docx, 2018 | piece about him by someone outside the graph | drop (**close call**) | filename-only, content unknown; a human may keep it as mentions only |
| 033205 | epstein | Email To | msg, 2016 | email to Epstein | drop | Epstein only |
| 033242 | epstein | Email To | msg, 2017 | email to Epstein | drop | Epstein only |
| 033274 | epstein | Email From | msg, 2018 | email from Epstein | drop | Epstein only |
| 033428 | epstein | Email To | msg, 2019 | email to Epstein | drop | Epstein only |

(Bates shown without the `HOUSE_OVERSIGHT_` prefix.)

**Proposed KEEP: 12 rows.** Registered documents 453 → 465. 6 new citations, all `documentary`, on 4 entities: `lawrence_krauss` (3), `tom_pritzker`, `darren_indyke`, `ken_starr`.

**Departure from the default, for the human to decide:** six proposed rows are title/filename-only hits: 010715, 019849, 019864 (`peggy_siegal`), 012103 (`virginia_giuffre`), 015650 (`dershowitz`) and 024271 (`blockchain_capital`). This ticket says to drop title-only hits "such as template names and news headlines". I read that as dropping templates and headlines, not every title hit. These six are the entity's own material or a court record about them, so I propose keeping them as `mentions` only, with no citation. The strict reading drops all six, leaving 6 rows. Then `peggy_siegal`, `virginia_giuffre`, `dershowitz` and `blockchain_capital` gain nothing. To apply it, delete the six from `KEEP` and re-run.

**Entities gaining a document (mentions): 8.** `peggy_siegal`, `virginia_giuffre`, `dershowitz`, `blockchain_capital`, `lawrence_krauss`, `tom_pritzker`, `darren_indyke`, `ken_starr`. None was undocumented: all 135 entities were already documented, so the documented figure is unchanged at 135/135.

Checks: dangling evidence 0 (every key resolves; `cue export`), `python3 -I scripts/check_counts.py --fix` run (documents 453 → 465 in README and site), `just check` passes.

**Code review (2026-12-09, standards + spec), fixed on the branch:**
- The generated header said "a human kept each one" before that had happened. It now says the rows are listed in the hand-maintained `KEEP` set.
- Clarity: `EMAIL_PARTY_COLUMNS` replaces a `PARTY_COLUMNS[1:]` slice. The cache path is derived from `CACHE` and is no longer stored twice. A comment states that `email` outranks `documentary` for an author who is also a party. The load-file block in `main()` moved into `apply_load_file()`. Constants moved to the section head, and test imports to the module top.
- A content note in the 028801 row was removed, and the 010715 reason says "filename" rather than "title".

**Review points left open:**
- `Status:` stays `ready-for-agent` as instructed. The remaining step is the human's KEEP confirmation, so `ready-for-human` may fit better.
- The retrieval date is the cached file's mtime, the same convention as the PDFs. With `--load-file PATH`, it is that copy's mtime.
- The sweep needs the cached CSV on every run while `KEEP` is non-empty. This is deliberate, so that a plain run never drops kept rows.
- The KEEP reasons and this table describe each row by category (newsletter, court filing, presentation). A human should confirm that this is acceptably far from the filenames.

**2026-12-09 KEEP set confirmed (human):** the 12 proposed rows (6 authored, 6 title/filename hits that describe the file itself). The two close calls (030600, 032735) stay dropped.
