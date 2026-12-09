# 25 — CourtListener re-sweep

Type: task
Status: done
Blocked by: 09, 13

Spec: [spec.md](../spec.md)

## What

ADR-006/008, SRC-011, SRC-013, SRC-014.

- **Token:** the file exists (mode 600, `COURTLISTENER_TOKEN` set; checked 2026-12-09). read `COURTLISTENER_TOKEN` from the environment and fail with a clear message if it's missing. Add a `just courtlistener` recipe that sources `a local env file outside the repo` (outside the repo, chmod 600). Never log the token.
- Re-sweep existing dockets. Add the 2026 cases: Phang v. Blanche, New Mexico v. DOJ, Doe v. FirstBank PR, Black v. House Oversight; Doe v. US 9:08-cv-80736 (SRC-013); Maxwell's appeal and habeas, denied Aug 2026 (SRC-014).
- Write `courtlistener_ids.cue` (docket IDs on entities that are parties) and register the key filings as `#Document` (doc_type `court_filing`) with evidence citations.
- Parties not in the graph go in Comments only.

## Done when

- New dockets linked; filings registered; the sweep runs via `just courtlistener`
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — sweep done (`just courtlistener`)

`scripts/courtlistener_sweep.py`, CourtListener REST v4. The token is read only from `COURTLISTENER_TOKEN` (the recipe sources `a local env file outside the repo`). The API throttles at 5 requests/min plus an hourly cap, so requests are spaced 13 s apart and every response is cached in `.cache/courtlistener/` (gitignored). A cold run takes about an hour; `--offline` rebuilds from the cache. Outputs: `courtlistener_ids.cue`, `courtlistener_documents.cue`, `courtlistener_evidence.cue`.

**Dockets swept (11):** US v. Maxwell 1:20-cr-330 (17318376); Giuffre v. Maxwell 1:15-cv-7433, now captioned Blatchford (4355835); Doe v. US 9:08-cv-80736 CVRA (4502088, nothing on RECAP after Dkt 479, 2020-01-10); Maxwell v. US 1:25-cv-10468 §2255 (72049995, denied 2026-08-25); US v. Maxwell 2d Cir. 22-1426 (66672526); Doe 1 v. JP Morgan 1:22-cv-10019 (65894178); Phang v. Blanche 1:26-cv-1417 (73246595); New Mexico v. DOJ 1:26-cv-2762 (73721948); Molchonova/Doe v. FirstBank PR 1:26-cv-5327 (73529283); Black v. House Oversight 1:26-cv-3084 (74743039); Black v. Garcia 1:26-cv-9663 (75072184). The six legacy opinion clusters resolve to dockets 15874983, 64311454, 64320017, 66672526, 2144697 and 3011962. Their documents stay registered under their old keys.

**Docket IDs linked (8):** `external_ids.courtlistener` now holds a docket ID, not a cluster ID, and goes only on named parties. When an entity is a party in several dockets, it gets the first one in the script's priority order.

- Matched exactly: maxwell (17318376), epstein (4355835), dershowitz (4355835), leon_black (65894178).
- Linked by review: jp_morgan ("JP Morgan Chase & Co." and "JPMorgan Chase Bank, N.A."), jes_staley ("James Edward Staley", third-party defendant), virginia_giuffre (the original plaintiff; her estate's administrator replaced her in the caption at Dkt 1370), brad_edwards (Edwards v. Epstein, legacy docket 3011962).
- Dropped: acosta and sigrid_mccawley had legacy cluster IDs but are not parties (acosta is not a party to Doe v. Epstein; McCawley is counsel). They are still named in the legacy documents' mentions.

**Filings registered (17, doc_type court_filing, IDs `CL-<docket>-<entry>`):** Maxwell 20-cr-330 Dkt 869 (§2255 denial); 25-cv-10468 Dkt 1 (§2255 motion); 2d Cir. Dkt 120 (rehearing en banc denied); Giuffre v. Maxwell Dkt 1, 1367, 1371; Doe v. US CVRA Dkt 1, 435, 478; Doe 1 v. JPM Dkt 1; Phang Dkt 1, 65; NM v. DOJ Dkt 1; FirstBank Dkt 1, 87; Black v. House Oversight Dkt 1; Black v. Garcia Dkt 1. Each party entity cites its dockets' filings as `court_filing` evidence. That adds 27 citations across 8 entities, all resolving.

**Unresolved:**
- The SCOTUS cert docket 24-1073 is not on CourtListener (the search returns 0). The 2d Cir. docket notes the cert filing (Dkt 123).
- Phang, New Mexico and FirstBank have no party in the graph, so their filings have empty `mentions`.
- Fuzzy hits held back (not linked): "Nadia Marcinko" (Giuffre v. Maxwell, misc. party) to nadia_marcinkova, which is probably the same person and needs a human; "Bradley J. Edwards" (Doe 1 v. JPM, a misc./counsel entry, not a party); "JAMES COMER" to james_comey, which is wrong.

**Parties not in the graph (comments only, no candidates; ADR-006):** Todd W. Blanche (defendant, official capacity), U.S. DOJ, State of New Mexico, Katie Phang, FirstBank Puerto Rico and First BanCorp, Julia Molchonova, House Committee on Oversight, James Comer, Robert Garcia, Boies Schiller Flexner LLP, Jordana H. Feldman, Reporters Committee for Freedom of the Press, Reps. Massie and Khanna (amici), Ian Torrington Blatchford, USVI, Miami Herald Media Co., Julie Brown, TGP Communications, Michael Cernovich, Daily News, NYP Holdings, Sharon Churcher, John Stanley Pottinger, Sarah Ransome, Sarah Vickers, Palm Beach Post and Palm Beach Daily News, Bruce Reinhart, Jay Lefkowitz, Martin G. Weinberg, Roy Black, Epstein Victims Compensation Program, The New York Times Co., and state AG amici/objectors in Doe 1 v. JPM (OR, DC, MD, NM, HI, MS, PA, TN, DE, NY, CT). Pseudonymous Doe parties are left out on purpose.
