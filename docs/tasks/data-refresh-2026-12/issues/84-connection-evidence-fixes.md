# 84 — Fix document types and gaps found in the connection evidence review

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Reading the candidates in `connection_evidence_review.cue` (ticket 76) turned up data problems that affect which citations can be accepted and how strong they are. Fix them, or record why a fix is not possible.

1. **Wrong `doc_type`.** The evidence strength of an accepted citation comes from the document's `doc_type`, so these overstate it:
   - Typed `court_filing` but not court filings: `PBSO-2005-INVESTIGATION` (a sheriff's investigation report), `NM-AG-2019-ZORRO` (a state attorney general's investigation), `MCC-DOJ-2019-DEATH` (an inspector general report), `EFTA02731039`, `EFTA02731082`.
   - Typed `financial_record`: `EFTA02730996`.
   - Typed `photograph`: `EFTA00010710`.

   Check each against its cached text or source and set the correct type. Then rerun `just connection-evidence --apply`: `EFTA02730996` is already cited on two connections (`apollo`–`leon_black`, `dechert_llp`–`epstein`), so their strength changes with its type. Ticket 76 holds `apollo`–`josh_harris` and `epstein`–`geoffrey_berman` until this is done.
2. **Registered mentions not found in the OCR text.** `EFTA02731039` lists `reid_hoffman`; `EFTA01333681` lists `nadia_marcinkova` and `sarah_kellen`. None of these names appears in the cached text. Confirm against the source and remove the mention if it is not there.
3. **Garbled cached text.** The cached text of `HOC-waitt-2026-04-30` is unreadable. Re-extract it, or note why it cannot be.
4. **Connections the passages do not support, for maintainer review.** For these, the candidate passages deny the relationship, describe a different one, or point to a third entity. Review each connection (keep, change `rel_type`, or remove) and record the decision here; do not change them without that review:
   - `apollo`–`epstein`
   - `dershowitz`–`epstein`: `rel_type` social or attorney
   - `harvard_university`–`wexner`
   - `bill_clinton`–`little_st_james`
   - `bill_clinton`–`lolita_express` (added from ticket 76's tier-2 review)
   - `bill_gates`–`zorro_ranch`
   - `epstein`–`melania_trump`
   - `bill_barr`–`dalton_school`: the tie in the sources is through `donald_barr`
5. **Stale review file.** Add `just connection-evidence --check` to `just check`, with a message naming the fix (`just connection-evidence`), so a data change cannot leave the review file stale.
6. **Documents with no cached text.** Candidates on these cannot be verified: `PBSO-2005-INVESTIGATION`, the `DB-SDNY-*` records, `NM-AG-2019-ZORRO`, `MCC-DOJ-2019-DEATH`, `USVI-2020-COMPLAINT`, `WEXNER-MANSION-DEED`, `FLIGHT-LOGS-N908JE`, and the older CourtListener clusters (metadata only). Fetch the text into the shared cache, or record per document why it cannot be fetched.

Also noted, no change asked: when a pair had no `connection_details` entry, `--apply` creates one that holds only `evidence`, with no `confidence`. vet and the site build accept this. Decide whether such entries should get a `confidence`, and from whom.

## Done when

- Each document in item 1 has a checked `doc_type`, and `--apply` has been rerun
- Items 2, 3 and 6 are fixed or each has a recorded reason
- Item 4 has a recorded maintainer decision per connection
- `just check` runs `connection-evidence --check`; `just check` passes

## Comments

**2026-12-10:** Items 1, 2, 3, 5 and 6 are done or have a recorded reason. Item 4 has maintainer decisions for six of its seven connections. Still open: `harvard_university`–`wexner` needs reading, and `bill_clinton`–`lolita_express` (added later) is pending a maintainer decision (both below).

**Item 1 (doc_type).** Each document was checked against its cached OCR text, or against its registered description where no text is cached.

| Document | Was | Now | Basis |
|---|---|---|---|
| EFTA02730996 | financial_record | report | A law firm's investigation memorandum to a company committee, filed as an SEC exhibit. It is not a ledger or statement. |
| EFTA02731039 | court_filing | report | An internal prosecution memorandum seeking charging authorization. It was never filed with a court. |
| EFTA02731082 | court_filing | report | An internal memorandum to the U.S. Attorney on potential co-conspirators. It was never filed. |
| PBSO-2005-INVESTIGATION | court_filing | report | A police investigation report. |
| NM-AG-2019-ZORRO | court_filing | report | A state attorney general's investigation. No court filing is known. |
| MCC-DOJ-2019-DEATH | court_filing | report | An inspector general report. |
| EFTA00010710 | photograph | email | An email with attachments, forwarded from a member of the public. The type comes from the DugganUSA strengths, so they were changed in `duggan_evidence.cue` and `documents_generated.cue` was regenerated. |

- `fbi_report` and `court_filing` did not fit any of these. `report` is the closest existing type.
- `--apply` was rerun after the change. `apollo`–`leon_black` and `dechert_llp`–`epstein` now cite EFTA02730996 as `documentary`, not `financial_record`.
- Nothing new was accepted under item 1. The two acceptances under item 4 below are maintainer decisions.
- **Follow-up.** Some hand-entered strengths still name the old types:
  - EFTA02731082 as `court_filing`: the `epstein` entity, plus two `connection_details` on one staff entity (to `epstein` and `maxwell`).
  - EFTA02730996: `court_filing` on `dechert_llp`, `testimonial` on `apollo`.
  - NM-AG-2019-ZORRO: `court_filing` on `zorro_ranch`.

  They were left for a decision.

**Item 2 (mentions).**
- **EFTA02731039:** `reid_hoffman` does not appear in the OCR text. It was removed from `mentions`. **Follow-up:** `lesley_groff`'s role text and her `reid_hoffman` connection still describe meetings this document does not show.
- **EFTA01333681:** a one-page passenger manifest. Neither `nadia_marcinkova` nor `sarah_kellen` appears in it, so both DugganUSA citations were removed. No citation is left, so the document is no longer registered: its stub is gone from `documents_generated.cue` and its entry from `documents_mirror.cue`. [UNCERTAIN] Some passenger lines in the OCR are blank and may be redactions. The source image is behind the DOJ age check and was not opened.

**Item 3 (garbled text).** The transcript's body font is an embedded subset with no Unicode map, so the extractor returned glyph IDs. The text was re-extracted with a Unicode map taken from a reference copy of the same font, whose glyph outlines were verified identical to the embedded subset. Ligatures were expanded. The result is readable and replaces the cached text.
- The House Oversight sweep was rerun offline. Only this transcript changed: it gains 13 mentions, and their testimonial citations.
- `just connection-evidence` then added 20 pending candidates.
- **Follow-up:** the reference font is not part of the repository. A cold-cache rerun of the sweep would produce the garbled text again.

**Item 4 (connections).** Every decision below was relayed by the coordinator.
- **`apollo`–`epstein`:** maintainer decision 2026-12-10: keep. Confidence `low`, rel_type `associate`, note "through Leon Black, per the review Apollo commissioned". The EFTA02730996 candidate is accepted, so the citation is `documentary`.
- **`dershowitz`–`epstein`:** maintainer decision 2026-12-10: rel_type `legal` in both directions, with the social and interview notes kept.
  - The six CourtListener docket filings among the candidates were read. None names Dershowitz in its text; his mention comes from the docket metadata, so none was cited.
  - The 2019 appellate opinion (`brown_v_maxwell`) states that he worked on Epstein's legal defense. That candidate is accepted on `dershowitz`→`epstein` and cited on `epstein`→`dershowitz`.
  - Confidence was raised from `low` to `medium`, because a court opinion states the relationship directly.
- **`harvard_university`–`wexner`:** pending maintainer decision; needs reading.
  - Finding: the only candidate (the majority report) mentions Harvard in a table of Epstein's institutional donations and in a footnote. It describes no Wexner–Harvard relationship.
  - Wexner's own transcript, which is not a candidate for this pair, describes visits to and contacts at Harvard but no donations.
  - Left unchanged.
- **`bill_clinton`–`little_st_james`:** maintainer decision 2026-12-10: confidence `low`, note "needs source". The candidate passages report the witnesses' denials, or put a third party's claim to them. None places him there.
- **`bill_gates`–`zorro_ranch`:** maintainer decision 2026-12-10: confidence `low`, note "needs source". His own transcript denies visiting the ranch, and no candidate places him there.
- **`epstein`–`melania_trump`:** maintainer decision 2026-12-10: confidence `low`, note "needs source; documented link runs through `trump`". In the candidate passages a witness denies knowing of a relationship, or her public statement is quoted. None documents a direct relationship.
- **`bill_barr`–`dalton_school`:** maintainer decision 2026-12-10: the direct edge was removed in both directions.
  - `donald_barr`–`dalton_school` (professional) and `bill_barr`–`donald_barr` (familial) both already existed. Each now cites the Barr deposition (testimonial, confidence `medium`): it refers to the witness's father as the school's headmaster.
- **`bill_clinton`–`lolita_express`** (added to item 4 by the coordinator): pending maintainer decision. Unchanged. Evidence gathered:
  - **(a) Flight logs.** `FLIGHT-LOGS-N908JE` mentions both entities and is a candidate, but its text is not held (item 6). It is the only registered flight log that mentions `bill_clinton`.
    - The cached DOJ OCR corpus holds unregistered pilot-logbook pages that name him on N908JE (a Boeing 727) on a May 2002 leg in Asia, with later legs marked "same as above". One example is HOUSE_OVERSIGHT_007917. 42 records name both the tail number and Clinton.
    - Registering one of these pages would give the edge a flight-log citation.
  - **(b) The deposition (HOC-bill-clinton-2026-02-27, around p.35).** "I don't know what that is" answers a question that used the nickname, right after his counsel asked what the term meant. The same exchange goes on to ask about "Jeffrey Epstein's plane". Elsewhere in the deposition he says he took Epstein's plane, and the committee introduces flight logs of 2002 trips as exhibits. [INFERRED] The answer concerns the nickname, not the aircraft.
  - **(c) Current edge.** Both directions are listed in `connections`, with no `connection_details` in either direction: no rel_type, no confidence, no evidence. The pair's four candidates (three depositions and the flight-log record) are all pending.
- Figures were refreshed with `check_counts.py --fix`.

**Item 5.** `just check` now runs `connection-evidence-check`, and so does Forgejo CI. On a stale review file it fails and names the fix (`just connection-evidence`). The script's own stale message names the same command.

**Item 6 (documents with no cached text).** Fetches went into the shared cache only.

| Document | Result |
|---|---|
| MCC-DOJ-2019-DEATH | Fetched. The public inspector general report (oig.justice.gov), with its PDF, text and manifest, is in the shared cache under `doc-text/`. It was published in 2023, so the registered date `2019-08` is wrong (not changed). `bill_barr` is a registered mention, but the report's text never names him. Follow-up, not changed. |
| DB-SDNY-* | Six of the seven Bates numbers appear as page stamps on records already in the cached DOJ OCR corpus: 0002962 → EFTA01284214, 0003972 → EFTA01285003, 0004924 → EFTA01285745, 0005122 → EFTA01285900, 0007748 → EFTA01288011, 0008151 → EFTA01288327. DB-SDNY-0000478 is only cited in other records; no stamped page was found. |
| PBSO-2005-INVESTIGATION | No registered URL. The cached OCR corpus holds two copies of a 2005 Palm Beach Police Department incident report for the same address (EFTA00007157, EFTA01729307). [INFERRED] This is the registered document, and its description names the wrong agency. Not changed. |
| NM-AG-2019-ZORRO | No registered URL, and no published document was found. Not fetched. |
| USVI-2020-COMPLAINT | No registered URL. The cached OCR corpus holds a later amended complaint in the same case, not the original 2020 complaint. Not fetched. |
| WEXNER-MANSION-DEED | No registered URL. City property records serve deeds as images, and no OCR tool is installed. Not fetched. |
| FLIGHT-LOGS-N908JE | No registered URL. The tail number appears in about 900 records of the cached OCR corpus. The court exhibit itself was not identified. Not fetched. |
| CourtListener opinion clusters (6) | Fetched through the API into the CourtListener cache. All six now have opinion text. |

`just check` passes.

**2026-12-12:** Mechanical follow-ups applied. Each was checked against the cached text or the registered data first.

- **EFTA00037679 retyped `flight_log` → `email`**, as for EFTA00010710: changed in `duggan_evidence.cue`, `documents_generated.cue` regenerated. Its text is a forwarded 2020 email from a member of the public that mentions the "Lolita Express flight logs"; it is not a log. Its one citation, on `lolita_express`, is now `email`.
- **Hand-entered strengths that named the old types**, now `documentary` (the strength `--apply` gives a `report`). Only the strength value changed:
  - EFTA02731082: `court_filing` on the `epstein` entity, and on the staff entity's `connection_details` to `epstein` and `maxwell`.
  - EFTA02730996: `court_filing` on `dechert_llp`, and the DugganUSA `testimonial` on `apollo` (in `duggan_evidence.cue`).
  - NM-AG-2019-ZORRO: `court_filing` on `zorro_ranch`.
- **MCC-DOJ-2019-DEATH.** The cached report's cover reads "23-085 / JUNE 2023", so the registered date is now `2023-06` (the ID is kept). The text never names Barr, nor uses "Attorney General" (case-insensitive, also across line breaks), so `bill_barr` was removed from its mentions. `just connection-evidence` dropped its pending candidate on `bill_barr`–`epstein`. Its rejected candidate on `bill_barr`–`mcc_manhattan` stays, because reruns keep decisions.
- **Correction to the 2026-12-10 comment, item 4 (c).** The four `bill_clinton`–`lolita_express` candidates are not pending: all four are `reject` in `connection_evidence_review.cue`, from ticket 76's tier-2 review batch 1. That includes `FLIGHT-LOGS-N908JE`, whose text is not held.
- Figures refreshed with `check_counts.py --fix`; `just check` passes.

Still open for the maintainer: item 4's `harvard_university`–`wexner` and `bill_clinton`–`lolita_express` (including whether to re-open the unread `FLIGHT-LOGS-N908JE` candidate); `lesley_groff`'s role text and `reid_hoffman` connection; the `PBSO-2005-INVESTIGATION` description; the reference font for the Waitt text; and whether evidence-only `connection_details` get a `confidence`.

**2026-12-12:** Remaining decisions, delegated by the maintainer ("fix as needed") and applied with the defaults the review prep proposed.

- **`harvard_university`–`wexner`:** kept, both directions `confidence: "low"` with a "Needs source" note, as for the other item-4 connections. No registered document states a tie; the Wexner transcript names Harvard only for visits and meetings.
- **`bill_clinton`–`lolita_express`:** kept, both directions `confidence: "low"` with a "Needs source" note. His deposition (p.17) says he travelled on Epstein's airplane without naming the aircraft. A 2002 pilot logbook page in the DOJ OCR corpus lists him on N908JE, but it is not a registered document, so it does not count yet (ADR-005). The `FLIGHT-LOGS-N908JE` candidate is set back to `pending`, because it was rejected without its text being read.
- **`lesley_groff`:** the role text no longer says she arranged meetings with `reid_hoffman`. The connection is kept in both directions at `confidence: "low"` with a "Needs source" note.
- **`PBSO-2005-INVESTIGATION`:** the description now names the Palm Beach Police Department. The two cached OCR copies that match it name Alfredo Rodriguez and the El Brillo Way address but never Juan Alessi, so the `juan_alessi` mention is unconfirmed (it may be redacted). Kept, not removed.
- **Waitt reference font:** no repository change. The re-extracted text stays in the shared cache. A cold-cache rerun needs the re-extraction step again.
- **`confidence` on evidence-only details:** left unset. A reviewer sets it per connection.

Follow-ups, not part of this ticket:

- Register flight-log pages as documents, one page per trip, through the House Oversight sweep. This would give `bill_clinton`–`lolita_express` a primary record.
- Connections to review in the next batch: `deutsche_bank`–`jes_staley`, `epstein`–`goldman_sachs`, `epstein`–`jeff_bezos`, `epstein`–`l_brands`, `epstein`–`victoria_secret`, `maxwell`–`trump`.

`just check` passes.
