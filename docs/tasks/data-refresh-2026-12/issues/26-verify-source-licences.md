# 26 — Verify source licences

Type: research
Status: ready-for-agent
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
