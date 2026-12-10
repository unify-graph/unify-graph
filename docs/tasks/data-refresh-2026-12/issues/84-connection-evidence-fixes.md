# 84 — Fix document types and gaps found in the connection evidence review

Type: task
Status: ready-for-agent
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
