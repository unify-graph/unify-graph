# 32 — Grand jury exhibits (Data Set 6)

Type: task
Status: done
Blocked by: 20

Spec: [spec.md](../spec.md)

## What

Ticket 20 found grand jury exhibits (presentations, indictments) in DOJ Data Set 6 alongside the transcripts, but did not register them. Maintainer decision 2026-12-09: register them if needed. Add `"grand_jury_exhibit"` to `#Document.doc_type` in `vocab.cue` and register the exhibits in `grand_jury_documents.cue`, using the same method and sources as ticket 20 (Wayback copies of page 1, doj-rescan IDs, Epstein Exposed OCR; never get past or around the DOJ age check). Skip any exhibit already registered under another doc_type, and list it in Comments.

## Done when

- Exhibits registered or listed as unconfirmed
- `just check` passes

## Comments

### 2026-12-09 — done

`vocab.cue` gains `"grand_jury_exhibit"` in `#Document.doc_type`. `grand_jury_documents.cue` registers 6 DS6 exhibits with that doc_type. Each has `court`, `year`, `source` and a one-line description built from the DOJ caption. No witness or victim names are included. The site document count goes from 447 to 453 (`check_counts.py --fix`). `just check` gives 0 mismatches.

**Method.** Same as ticket 20. The doj-rescan manifest (hashes-2026-09-14, digest verified) lists 13 Data Set 6 files, and all 13 are now classified: 6 transcripts (ticket 20), 6 exhibits (here) and EFTA00008870 (skipped, below). I read page 1 and the last page of each PDF from Wayback copies whose byte sizes match the manifest. Snapshots: 8599, 8863 and 8892 from 2026-03-18; 8716 from 2026-02-25; 8998 the closest 2026 capture; 8874 and 8708 from 2025-12-20, outside ticket 20's 2026-01..05 window. The DOJ age gate was not touched. Epstein Exposed OCR was not needed.

**Registered, by grand jury (all S.D.N.Y.)**

- US v. Epstein, 2019: EFTA00008599, presentation dated 2019-06-18. Page 1 says "Presentation", not "Grand Jury Presentation". It's matched to the 2019-06-18 session (EFTA00008529) and flagged in `notes`.
- US v. Maxwell, 2020:
  - EFTA00008716, grand jury presentation dated 2020-06-29
  - EFTA00008892, a copy of the same presentation stamped "Grand Jury Exhibit"
  - EFTA00008874, the sealed indictment (20 Cr.)
  - EFTA00008998, a copy of the S1 superseding indictment (S1 20 Cr. 330 (AJN)) stamped "Grand Jury Exhibit"
- US v. Maxwell, 2021: EFTA00008863, grand jury presentation dated 2021-03-29.

**Skipped (already registered under another doc_type):** EFTA00008870, the message-log exhibit, is `efta_release` in `documents_generated.cue` (DugganUSA). It's left as is; a human may retype it.

**Unconfirmed, for a human**

- EFTA00008874: the return date is on neither page 1 nor page 18, so it has no `date`. The 2020-07-08 transcript (EFTA00008708) refers to the indictment returned "last week". `[UNCERTAIN]` 2020-06-29; not checked against the docket.
- EFTA00008998: `date: 2020-07-08` is inferred. The 2020-07-08 session presents a proposed superseding indictment that fixes two clerical errors, but I didn't check the return. `[UNCERTAIN]` The exhibit stamp suggests it was also shown to a later grand jury, likely the 2021-03-29 S2 session.
- EFTA00008892: page 1 doesn't say which session the stamped copy was shown to.
- EFTA00008874 has no exhibit stamp. It's typed `grand_jury_exhibit` because it sits in the DS6 grand jury set; `court_filing` would also fit.
