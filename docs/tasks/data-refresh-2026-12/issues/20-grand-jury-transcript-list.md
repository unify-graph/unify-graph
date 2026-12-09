# 20 — Grand jury transcript list

Type: task
Status: ready-for-agent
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
