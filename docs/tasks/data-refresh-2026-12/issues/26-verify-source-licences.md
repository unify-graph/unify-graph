# 26 — Verify source licences

Type: research
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Ticket 09 recorded `licence: "unverified"` for sources whose terms nobody had checked. ADR-009 makes licence the deciding fact for what we may publish (CC BY 4.0 site), so each one needs a cited answer.

| SRC | Source | What to find |
|---|---|---|
| 002 | epsteininvestigation.org (defunct) | Terms as of the 2026-02-15 Wayback capture; whether stored IDs are fine to keep |
| 007 | DugganUSA EFTA API | API/site terms; reuse of citations and descriptions |
| 009 | LittleSis | Published data licence (believed CC BY-SA, **unverified**) and whether bare IDs are affected |
| 011 | CourtListener | API/data terms (Free Law Project); bulk-data licence |
| 020 | MuckRock | Terms for FOIA documents and metadata |
| 022 | rhowardstone/doj-rescan | Repo licence (same CC BY-NC-SA as SRC-004?) |
| 008 | OpenSanctions | Exact licence and version for the dataset served via yente (currently just "non-commercial") |

For each, record:
- the licence name and version, with a URL to the primary terms page;
- what we may publish: full properties, IDs only, or nothing;
- whether ShareAlike or NonCommercial terms affect the CC BY 4.0 site.

Use primary sources only (the provider's own terms page or LICENSE file). Mark anything you can't confirm `[UNCERTAIN]`.

## Done when

- `docs/source-licences-2026-12-research.md` written, with a citation per claim.
- `.kb/sources.cue` `licence` fields updated from "unverified" to the verified value, or left as is with a reason.
- Any source whose terms conflict with publishing IDs is flagged in Comments as a decision for the maintainer.
- `.kb` passes `cue vet -c=false .`

## Answer

See [`docs/source-licences-2026-12-research.md`](../../../source-licences-2026-12-research.md)
(researched 2026-12-09, with a citation for every claim and a summary table).

| SRC | Verified licence | May publish |
|---|---|---|
| 002 | No named licence. Its own terms (Feb 2026 Wayback) allow use for research, journalism or any lawful purpose, with attribution | IDs, with the credit line now in `attribution` |
| 007 | `[UNCERTAIN]`: only DRAFT terms, which say "Do not pass it on to others". Left `unverified` | EFTA IDs (DOJ's). DugganUSA labels: see decision 1 |
| 008 | CC BY-NC 4.0 (`default` 20261209125437-tfx, yente civic manifest) | Bare IDs only (ADR-009, unchanged) |
| 009 | CC BY-SA 4.0 | Bare IDs only; properties would trigger ShareAlike |
| 011 | Court records are public domain; bulk data is under the Public Domain Mark 1.0. API data licence not stated `[UNCERTAIN]`. FCRA use restriction | IDs and properties |
| 020 | MuckRock ToS: no commercial or derivative use, no data mining or robots. FOIA documents are US government works | The documents, not MuckRock metadata; see decision 3 |
| 022 | None declared. **Not** CC BY-NC-SA | Hashes, status and tag; see decision 2 |

`.kb/sources.cue` and `docs/sources/README.md` are updated to match. SRC-022's column list is
corrected to 8 columns.

## Comments

**2026-12-09 (agent, ticket 26): decisions for the maintainer.** None of them blocks the IDs
already published.

1. **SRC-007 DugganUSA vs ADR-009.**
   - ADR-009 lists DugganUSA as a "CC BY-compatible or public-domain" source. Its only terms
     (analytics.dugganusa.com/terms) are a draft "pending legal review". They grant no open
     licence and say "Do not pass it on to others. You need our written okay first." It is
     unclear whether they cover the Epstein search API.
   - EFTA IDs are DOJ's own identifiers and are safe to publish.
   - But `duggan_evidence.cue`'s strength labels are DugganUSA's `doc_type`, mapped by
     `DOCTYPE_TO_STRENGTH` (commit `ae15faa`). The entity↔document pairing also comes from
     DugganUSA. `documents_generated.cue` derives `doc_type` from those labels. Descriptions
     are generic (282/282), so no snippet text is published.
   - Options:
     - (a) ask DugganUSA for written permission or a licence;
     - (b) keep publishing the pairings but re-derive the labels from the DOJ documents
       ourselves;
     - (c) accept the risk, on the view that document-type labels are uncopyrightable facts.
   - Either way, ADR-009's wording should be amended.
2. **SRC-022 doj-rescan hashes.** The repo declares no licence. May we publish SHA-256 hashes,
   HTTP status and the release tag (ticket 21's `#Document.mirror`) taken from it? They are
   facts anyone can reproduce by hashing the justice.gov files, and the release calls itself
   "a citable, permanent record". `[INFERRED]` This is low risk with attribution (already in
   `attribution`). An alternative is to ask Rye Howard-Stone to add a licence.
3. **SRC-020 MuckRock (when un-deferred).** The ToS forbid "data mining, robots, or similar
   data gathering and extraction tools" and any "derivative use". An automated sweep would
   breach them, and the ToS don't say whether the API is exempt. Decide before building a
   sweep: hand-curate document links, or ask MuckRock. Nothing published today is affected.

Not a conflict: LittleSis CC BY-SA 4.0 applies to bare IDs only through attribution.
ShareAlike attaches to adaptations, so the site stays CC BY 4.0 while it publishes no LittleSis
properties `[INFERRED]`. Side note: `littlesis_ids.cue` says 88 matched, while SRC-009's
description says 86. I left the count alone; `just check` does not flag it.
