# Source licences: verification of the "unverified" sources (2026-12)

**Researched:** 2026-12-09, for [ticket 26](tasks/data-refresh-2026-12/issues/26-verify-source-licences.md).
**Scope:** SRC-002, 007, 008, 009, 011, 020 and 022 in [`.kb/sources.cue`](../.kb/sources.cue).
**Rule applied:** ADR-009. The site is published under CC BY 4.0. Published data may carry facts
only from CC BY-compatible or public-domain sources, plus bare identifiers with attribution.

Only primary sources are cited: the provider's own terms page, LICENSE file, API docs or source
repository. Where the live page refused automated access, the citation is to the provider's own
source code or a Wayback capture of the provider's page, and the row says so. Every claim below
carries a citation. Markers follow the repo convention: `[VERIFIED]` means I read the cited text
myself on 2026-12-09, `[INFERRED]` is my reading of that text, and `[UNCERTAIN]` means the
answer could not be confirmed.

None of this is legal advice. The "may publish" column is how the cited terms apply to ADR-009,
not a legal opinion.

## Summary

| SRC | Source | Licence / terms (version) | Primary URL | May publish | NC / SA effect on the CC BY 4.0 site | Decision needed? |
|---|---|---|---|---|---|---|
| 002 | epsteininvestigation.org (defunct) | No named licence. Its own terms say free to use "for research, journalism, academic work, or any other lawful purpose", with attribution requested (Feb 2026 captures) | [developers, 2026-02-17](https://web.archive.org/web/20260217045115/https://www.epsteininvestigation.org/developers), [download, 2026-02-15](https://web.archive.org/web/20260215114514/https://www.epsteininvestigation.org/download) | IDs, with attribution. Keep the frozen overlay | None: no NC or SA term | No |
| 007 | DugganUSA EFTA search API | **[UNCERTAIN]** Only draft terms exist ("DRAFT — pending legal review"). No open licence. They forbid passing the data on without written consent | [analytics.dugganusa.com/terms](https://analytics.dugganusa.com/terms) | EFTA IDs (DOJ identifiers) are safe. DugganUSA's own `doc_type` labels and person↔document tagging are **not cleared** | No CC licence at all, so not "CC BY-compatible" as ADR-009 assumes | **Yes** |
| 008 | OpenSanctions (`default` via yente civic manifest) | **CC BY-NC 4.0** | [opensanctions.org/licensing](https://www.opensanctions.org/licensing/), [non-commercial use](https://www.opensanctions.org/docs/commercial/exemption/) | Bare IDs with attribution (ADR-009). No properties | NC: properties would grant commercial rights we do not hold. IDs are already handled by ADR-009 | No (ADR-009 covers it) |
| 009 | LittleSis | **CC BY-SA 4.0** (database). The API licence depends on BY-SA compliance | [terms_of_use.en.md @62d7fb0](https://github.com/public-accountability/littlesis-rails/blob/62d7fb05d01b7d03fc55c967dc87dfbd6847dae6/config/pages/terms_of_use.en.md) | Bare IDs with attribution. No properties | SA: published LittleSis properties (relationships, bios) would make the dataset an adaptation that must be BY-SA | No for IDs |
| 011 | CourtListener (Free Law Project) | Bulk data: **Public Domain Mark 1.0**. API: ToS (last modified 2026-07-29) names no data licence `[UNCERTAIN]`. FCRA use restriction | [bulk-data](https://www.courtlistener.com/help/api/bulk-data/), [terms](https://www.courtlistener.com/terms/) | IDs and properties (court records are public domain; bulk data is PDM) | None. The FCRA restriction can't pass through a CC BY licence (see below) | No |
| 020 | MuckRock | ToS: limited, non-transferable licence. No resale or commercial use, no "derivative use", no "data mining, robots". Released FOIA documents are US government works | [Wayback 2026-12-07 of muckrock.com/tos](https://web.archive.org/web/20261207072639/https://www.muckrock.com/tos/) | Government documents themselves (17 USC 105) and links. Not MuckRock-authored metadata. No automated sweep | MuckRock's own content is all-rights-reserved and non-commercial | **Yes** (when un-deferred) |
| 022 | rhowardstone/doj-rescan | **None declared.** Not CC BY-NC-SA | [repo @73c0666](https://github.com/rhowardstone/doj-rescan/tree/73c0666e0053408169c50cf02170814854b2d96a), [release](https://github.com/rhowardstone/doj-rescan/releases/tag/hashes-2026-09-14) | Hashes, HTTP status and release tag (reproducible facts), pending a decision | No licence, so no NC or SA terms, and also no grant | **Yes** |

## SRC-002 — epsteininvestigation.org (defunct)

The site has been retired since late May 2026 (sources.cue). Its own terms pages survive only in
the Wayback Machine. The overlay is frozen at the 2026-02-15 data captures, so I read the
captures closest to that date.

- `[VERIFIED]` The `/download` page captured 2026-02-15 11:45:14 (the same crawl second as the
  entity CSV capture `20260215114518`) says: "Is the data free to download? Yes. All data is
  derived from public government releases and is freely available for research, journalism,
  and educational purposes." It also says: "Can I use this data in my research or article?
  Yes. Please cite the Epstein Document Archive (epsteininvestigation.org) as your data source.
  The underlying documents are U.S. government releases in the public domain."
  ([capture](https://web.archive.org/web/20260215114514/https://www.epsteininvestigation.org/download))
- `[VERIFIED]` The `/developers` (API) page. The earliest capture is 2026-02-17, two days after
  the overlay data; there is no 2026-02-15 capture. It says: "Attribution Please credit
  'Epstein Document Archive (epsteininvestigation.org)' when using this data in publications or
  applications." It also says: "You are free to use the API for research, journalism, academic
  work, or any other lawful purpose. We appreciate attribution to the Epstein Document Archive."
  ([capture](https://web.archive.org/web/20260217045115/https://www.epsteininvestigation.org/developers))
- `[VERIFIED]` The two pages differ: `/download` names "research, journalism, and educational
  purposes", while `/developers` says "any other lawful purpose". Neither names a licence.
- `[VERIFIED]` No `/terms`, `/terms-of-service`, `/terms-of-use`, `/legal`, `/license`,
  `/licence` or `/privacy` page was ever captured (Wayback CDX, checked 2026-12-09). The
  `/about` page (capture 2026-02-16) has no licence text either.
- `[INFERRED]` Keeping and publishing the 54 frozen name IDs with attribution fits both
  statements. Publication on a CC BY 4.0 site is a lawful use, and the IDs are slugs, not
  expressive content. The narrower "research, journalism, educational" wording on `/download`
  is not a NonCommercial term. The credit line is added to `attribution` in sources.cue.

## SRC-007 — DugganUSA EFTA search API

- `[VERIFIED]` The sweep calls `https://analytics.dugganusa.com/api/v1/search`
  (`scripts/duggan_sweep.py:30`). The Epstein index now redirects to `epstein.dugganusa.com` and
  calls itself "Our data-mastery demonstration, not a product."
  ([analytics.dugganusa.com/epstein/](https://analytics.dugganusa.com/epstein/))
- `[VERIFIED]` The only terms are at [analytics.dugganusa.com/terms](https://analytics.dugganusa.com/terms)
  (`www.dugganusa.com/terms` redirects there). They are headed "DRAFT — pending legal review,
  effective upon publication." They say they "cover our threat intelligence feed and our search
  API". They describe the data as "lists of risky IP addresses, domains and file hashes". Under
  "Rules for using the data" they say: "Do not resell our feed. Do not pass it on to others. You
  need our written okay first."
- `[VERIFIED]` Neither the terms nor the Epstein search page names any open licence.
- `[UNCERTAIN]` It is unclear whether "our search API" includes the Epstein search API. The terms
  only describe threat-intel data, and they are a draft.
- `[VERIFIED]` What the repo takes from DugganUSA:
  - **EFTA IDs.** These are DOJ document identifiers (SRC-001, US government work).
  - **Strength labels** in `duggan_evidence.cue` (`testimonial`, `email`, `flight_log`, ...).
    These are DugganUSA's own `doc_type` values, mapped through `DOCTYPE_TO_STRENGTH`
    (introduced in commit `ae15faa`, e.g. `"deposition": "testimonial"`). The
    `documents_generated.cue` `doc_type` is derived from them in turn
    (`scripts/duggan_sweep.py:154-156`).
  - **The entity↔document pairing.** Which person a document mentions comes from DugganUSA's
    search hits and `people` tags.
  - **Descriptions.** All 282 `documents_generated.cue` descriptions are the generic
    "EFTA document cited by DugganUSA". No DugganUSA snippet text is published.
- `[INFERRED]` EFTA IDs are safe to publish whatever DugganUSA's terms say: they are DOJ's
  identifiers, and each one can be checked against SRC-001. The doc-type labels and the pairing
  are DugganUSA-derived properties. Their reuse is not cleared by any licence, and the draft
  terms, if they apply, forbid passing the data on. ADR-009 lists DugganUSA among the "CC
  BY-compatible or public-domain sources", which this research does not support. See the
  maintainer decision in the ticket.
- **Licence field:** left `unverified` with this reason.

## SRC-008 — OpenSanctions

- `[VERIFIED]` The licensing page footer says: "The data is licensed under the terms of
  Creative Commons 4.0 Attribution NonCommercial", linking to
  `https://creativecommons.org/licenses/by-nc/4.0/`.
  ([opensanctions.org/licensing](https://www.opensanctions.org/licensing/))
- `[VERIFIED]` The non-commercial use page says: "The complete database is published under the
  Creative Commons BY-NC 4.0 license and available as a bulk download without a sign-up or API
  key." It also says: "You can also run our on-premise API (yente) on your own hardware…"
  ([opensanctions.org/docs/commercial/exemption](https://www.opensanctions.org/docs/commercial/exemption/))
- `[VERIFIED]` What we serve: `deploy/yente/compose.yml` uses `YENTE_MANIFEST:
  /app/manifests/civic.yml`. That manifest loads scope `default` from
  `https://data.opensanctions.org/datasets/latest/index.json`
  ([civic.yml @6e8d6db](https://github.com/opensanctions/yente/blob/6e8d6dbc2bbb2021a2b2472316d4265e9d620455/manifests/civic.yml)).
  The local yente `/catalog` reports dataset `default`, version `20261209125437-tfx`.
- `[VERIFIED]` The `default` dataset's `index.json` has no licence field, so the licence
  comes from the website pages above.
- `[INFERRED]` Because of the NC term, OpenSanctions properties can't go on a CC BY site. Bare
  IDs with attribution are what ADR-009 already allows. This research changes nothing there; it
  only pins the version (CC BY-NC 4.0).

## SRC-009 — LittleSis

The live littlesis.org pages refused automated access (an Anubis bot challenge, 2026-12-09).
The citations below are to LittleSis's own source repository, which holds the text that
littlesis.org renders, pinned to `main` at `62d7fb0` (2026-11-03).

- `[VERIFIED]` Terms of Use: "the data residing in the LittleSis Database is licensed under the
  Creative Commons Attribution-ShareAlike 4.0 International License". Under "Use of the
  LittleSis API": "Subject to your compliance with the CC-BY-SA 4.0 licensing terms applicable
  to the LittleSis Database … PAI hereby grants you a limited, revocable, non-exclusive,
  non-transferable, non-sublicensable license … to use the LittleSis API".
  ([terms_of_use.en.md](https://github.com/public-accountability/littlesis-rails/blob/62d7fb05d01b7d03fc55c967dc87dfbd6847dae6/config/pages/terms_of_use.en.md))
- `[VERIFIED]` Every API response carries `"copyright": "LittleSis CC BY-SA 4.0", "license":
  "https://creativecommons.org/licenses/by-sa/4.0/"`.
  ([app/utility/api.rb](https://github.com/public-accountability/littlesis-rails/blob/62d7fb05d01b7d03fc55c967dc87dfbd6847dae6/app/utility/api.rb))
- `[VERIFIED]` The bulk data page: "LittleSis.org provides copies of our entire dataset
  licensed under a Creative Commons Attribution-ShareAlike License" (linking to by-sa/4.0).
  ([bulk_data.html.erb](https://github.com/public-accountability/littlesis-rails/blob/62d7fb05d01b7d03fc55c967dc87dfbd6847dae6/app/views/pages/bulk_data.html.erb))
- `[VERIFIED]` The repo publishes only `external_ids.littlesis` (`littlesis_ids.cue`). The raw
  results (`scripts/littlesis_results.json`) are gitignored.
- `[INFERRED]` ShareAlike applies to adaptations. Bare numeric IDs that we matched ourselves,
  with attribution, are not an adaptation of the LittleSis database, so they don't make the
  site BY-SA. Publishing LittleSis relationships or other properties would. This confirms the
  belief recorded in the ticket.

## SRC-011 — CourtListener (Free Law Project)

- `[VERIFIED]` The bulk data page has a "Copyright" section: "Our bulk data files are free of
  known copyright restrictions." It shows the Public Domain Mark
  (`https://creativecommons.org/publicdomain/mark/1.0/`).
  ([courtlistener.com/help/api/bulk-data/](https://www.courtlistener.com/help/api/bulk-data/))
- `[VERIFIED]` The Terms of Service (privacy section "Last modified: July 29, 2026"; copyright
  policy "Updated: August 5, 2026") say "judicial opinions, motions, and other filings are
  generally in the public domain". They also say "other court filings may contain third-party
  copyrighted works". They do not name a licence for API data.
  ([courtlistener.com/terms/](https://www.courtlistener.com/terms/))
- `[VERIFIED]` The same terms add a use restriction: Free Law Project "is not a consumer
  reporting agency under the Fair Credit Reporting Act ('FCRA')". Users agree not to use the
  site "and any information derived therefrom" as a factor in eligibility decisions (credit,
  employment and similar).
- `[VERIFIED]` The REST API help pages (`/help/api/`, `/help/api/rest/`) contain no licence
  statement.
- `[UNCERTAIN]` Whether data fetched through the v4 API is covered by the bulk data's Public
  Domain Mark. No page says so. The underlying records are court records either way.
- `[INFERRED]` We may publish CourtListener cluster and docket IDs and the case metadata we
  hold. The FCRA restriction binds us as users. It can't be passed on through a CC BY licence,
  but it doesn't stop publication. A one-line notice on the site would be prudent.

## SRC-020 — MuckRock

The live `muckrock.com/tos/` returned HTTP 403 to automated clients on 2026-12-09, so the
citation is the provider's page as captured by the Wayback Machine two days earlier.

- `[VERIFIED]` "MuckRock grants you a limited, non-exclusive, non-transferable,
  non-sublicensable license to access and make use of MuckRock Services. This license does not
  include any resale or commercial use of any MuckRock Services, or its contents; … any
  derivative use of any MuckRock Service or its contents; or any use of data mining, robots, or
  similar data gathering and extraction tools."
  ([Wayback 2026-12-07](https://web.archive.org/web/20261207072639/https://www.muckrock.com/tos/))
- `[VERIFIED]` The same page says: "No MuckRock Services, part or whole, may be reproduced,
  duplicated, copied, sold, resold, visited or otherwise exploited for any commercial purpose
  without the express written consent of MuckRock." It also says content from other users is
  "for your information and personal use only".
- `[VERIFIED]` The page names no open licence. The source repo is AGPL-3.0, but that covers the
  code, not the content ([MuckRock/muckrock](https://github.com/MuckRock/muckrock)).
- `[INFERRED]` FOIA releases from federal agencies are US government works (17 USC 105), and
  MuckRock's terms can't add copyright to them. Citing such a document, or republishing it with
  a link, is fine. MuckRock-authored metadata (request text, summaries, tags) is not
  publishable on a CC BY site. An automated sweep of MuckRock pages would breach the "data
  mining, robots" clause. Whether the documented API is exempt is not stated `[UNCERTAIN]`.
  SRC-020 is deferred, so nothing published today is affected.

## SRC-022 — rhowardstone/doj-rescan

- `[VERIFIED]` GitHub reports `license: null` for the repo. The top level at HEAD `73c0666`
  holds `.github`, `README.md`, `get_cookies.py`, `manifest.csv`, `merge_results.py` and
  `rescan.py`, with no LICENSE file. The README contains no "licen", "copyright", "public
  domain" or "Creative Commons" text.
  ([repo @73c0666](https://github.com/rhowardstone/doj-rescan/tree/73c0666e0053408169c50cf02170814854b2d96a))
- `[VERIFIED]` The release notes for `hashes-2026-09-14` don't mention a licence. They describe
  the file as "a citable, permanent record". They list 8 columns: `efta, dataset, status,
  content_length, actual_bytes, sha256, content_type, last_modified`. They count 1,393,164
  rows, 1,388,257 with a valid SHA-256, 4,901 HTTP 404, and 6 "Other (too large / 502)".
  ([release](https://github.com/rhowardstone/doj-rescan/releases/tag/hashes-2026-09-14))
  This matches the ticket 21 agent's independent check.
- `[VERIFIED]` So the answer to the ticket's question is **no**: it is not under the CC
  BY-NC-SA of SRC-004 or any other declared licence.
- `[INFERRED]` With no licence there is no NC or SA term, but also no grant. We store and
  publish only SHA-256, HTTP status and the release tag. Anyone can reproduce these facts by
  hashing the files justice.gov serves. The release notes invite citation. The remaining
  question is whether to publish hashes taken from a compilation that carries no grant. See the
  maintainer decision in the ticket.

## Changes made

- `.kb/sources.cue`:
  - `licence` updated for SRC-002, 008, 009, 011, 020 and 022. SRC-007 stays `unverified`, with
    the reason.
  - SRC-002 gains an `attribution` line.
  - SRC-022's description now lists the 8 columns and the 6 "other" rows.
- `docs/sources/README.md`: the same licence facts, mirrored in the tables.
