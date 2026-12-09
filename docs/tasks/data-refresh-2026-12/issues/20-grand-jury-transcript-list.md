# 20 — Grand jury transcript list

Type: task
Status: done
Blocked by: 10, 13

Spec: [spec.md](../spec.md)

## What

ADR-008, SRC-006. Build a hand-curated list of the EFTA IDs that are grand jury transcripts (Florida federal 2005/2007, SDNY 2019, Maxwell 2020). They sit on DOJ's Court Records pages. The Florida ones are verified; which SDNY/Maxwell EFTA files are transcripts is UNCERTAIN (see both research notes).

- Write `grand_jury_documents.cue`: each EFTA ID gets `doc_type: "grand_jury_transcript"`, court, year and `source`.
- DOJ PDFs sit behind an age check and bot protection. Use the doj-rescan manifest (ticket 21) or Wayback/DocumentCloud mirrors to identify files. Don't bypass the age check with automation.
- Mark any ID whose classification you can't confirm in a `notes` field, and list them under Comments for a human.
- Judge Preska's 2026-08-11 order (Giuffre v. Maxwell, Dkt 1367) may lead to more grand-jury-subpoena material. Note it, no action.

## Done when

- Florida transcripts registered; SDNY/Maxwell either registered or listed as unconfirmed
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — done

`grand_jury_documents.cue` registers 27 EFTA IDs with `doc_type: "grand_jury_transcript"`. Each one has `court`, `year`, `date`, `source` (the DOJ data set) and a one-line description. Witness names are left out. `just check` gives 0 mismatches.

**Correction to the research notes:** the DOJ Court Records folder "In re Grand Jury 05-02 & 07-103" (EFTA02819479/485/488/502) holds the July 2025 unsealing docket in 9:25-mc-80920, not transcripts: Dkt 1 petition, Dkt 2 order for supplemental briefing, Dkt 3 US response, Dkt 4 order denying. I checked page 1 of each Wayback copy. They are not registered. They could become `court_filing` documents in a later ticket. The transcripts themselves are in Data Sets 6, 7 and 9.

**Method.** I read the page-1 caption of each DOJ PDF from a Wayback copy (snapshots from 2026-01 to 2026-05), or from Epstein Exposed OCR where noted. File boundaries and data-set numbers come from the doj-rescan manifest, and only its IDs were used. I did not bypass the DOJ age gate. Candidates came from Epstein Exposed full-text searches for caption phrases ("Grand Jury #07-103", "05-02 (WPB)", "Acting Grand Jury Reporter", "UNITED STATES GRAND JURY", "OFFICIAL REPORTING SERVICE", "TESTIMONY OF SPECIAL AGENT", "foreperson"), plus the DS6 and DS7 files (all but two, listed under "Not checked").

**Registered, by court and year**

- S.D. Fla. FGJ 07-103, 2007 (18):
  - 02-06: EFTA00009632, EFTA00085291 (390-page compilation; only page 1 checked), EFTA00223910 (Ex. 17)
  - 02-27: EFTA00009448
  - 03-20: EFTA00009478, EFTA00179366, EFTA00223938 (Ex. 20)
  - 04-24: EFTA00009502, EFTA00009586 (Maxwell trial copy), EFTA00179389, EFTA00223961 (Ex. 21), EFTA00223971 (Ex. 22)
  - 05-08: EFTA00009440, EFTA00179399, EFTA00224005 (Ex. 24)
  - 05-15: EFTA00009512, EFTA00224040 (Ex. 27)
  - 05-22: EFTA00224077 (Ex. 29)
- S.D. Fla. FGJ 07-103, 2008 (1): EFTA00179301 (2008-03-18)
- S.D.N.Y. 2019, US v. Epstein (2): EFTA00008529 (2019-06-18), EFTA00008585 (2019-07-02)
- S.D.N.Y. 2020–21, US v. Maxwell (4): EFTA00008631 (2020-06-29), EFTA00008708 (2020-07-08), EFTA00008920 (copy of 2020-06-29 stamped as a grand jury exhibit), EFTA00008744 (2021-03-29)
- S.D.N.Y. 2019, US v. Noel & Thomas (1): EFTA00079304 (2019-11-14). This grand jury is not one of the four named in SRC-006. It's registered with a `notes` flag; a human may drop it.
- Unconfirmed (1): EFTA00009550. It's in DS7 among the 07-103 transcripts and hits "foreperson" and "duly sworn". There's no Wayback copy and the OCR lookup was rate-limited. Its `notes` say UNCONFIRMED.

Three IDs were classified from Epstein Exposed OCR only: EFTA00223910, EFTA00179366 and EFTA00179389. None of the 27 IDs was already registered in another `*.cue` file, so there are no doc_type conflicts.

**For a human**

- **FGJ 05-02 (2005/2006):** no transcript found `[NOT_FOUND]`. The "05-02 (WPB)" searches return only subpoenas: EFTA00223896, and EFTA00226396, a 453-page subpoena compilation.
- **DS6 grand jury exhibits, not registered:** presentations EFTA00008599 (2019-06-18), EFTA00008716 and EFTA00008892 (2020-06-29), and EFTA00008863 (2021-03-29); message-log exhibit EFTA00008870 (already `efta_release` via DugganUSA); indictments EFTA00008874 and EFTA00008998. Decide whether exhibits need their own doc_type.
- **SDNY Court Records folders (19-cr-490, 84 files; 20-cr-330, 1,314 files):** the files sampled are docket filings. EFTA02824354 is Dkt 32, the remand order, and EFTA02824517 is Dkt 53, the 2019-08-27 hearing. EFTA02824389 (74 pp.) has no Wayback copy. `[UNCERTAIN]` whether any grand jury transcript sits in these folders. The DS6 copies above look like the unsealed set.
- **FL state 2006 grand jury:** a copy sits in the Aronberg Court Records folder (EFTA02732405, per Epstein Exposed search). It's out of scope and not registered.
- Not checked: EFTA00009658 (DS7; no Wayback copy), EFTA00009622 (DS7; handwritten notes, couldn't classify), other files in DS9 next to the exhibit series (for example EFTA00179434 onward), and DS8–12 beyond the search hits.
- **Watch item:** Judge Preska's order of 2026-08-11 (Giuffre v. Maxwell, Dkt 1367) lets DOJ produce the Boies Schiller grand-jury-subpoena material under EFTA. Nothing has been posted yet, and no action was taken.
