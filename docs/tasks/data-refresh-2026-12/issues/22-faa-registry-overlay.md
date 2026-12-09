# 22 — FAA registry overlay

Type: task
Status: done
Blocked by: 09, 10

Spec: [spec.md](../spec.md)

## What

ADR-006, SRC-018. FAA releasable aircraft registry (bulk ZIP).

- Add `external_ids.faa` (N-number) for `Aircraft` entities (today: `lolita_express` in `properties.cue`; confirm its N-number(s), e.g. N908JE).
- Register the registration/deregistration records as `#Document`s (doc_type `registry_record`, new in ticket 10; id `FAA-<N-number>-<date>`) and cite them as evidence on the aircraft entity and on registered-owner entities in the graph.
- Never raises candidates: owners not in the graph are only listed in Comments.

## Done when

- Aircraft entities carry N-numbers and at least one FAA document each
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — implemented

- `scripts/faa_registry.py` downloads the bulk ZIP into gitignored `.cache/faa/`, extracts only MASTER/DEREG/ACFTREF (basename `*.txt`) into a fresh `extract/` dir, and writes `faa_ids.cue` + `faa_documents.cue`. Run with `python3 -I scripts/faa_registry.py [--zip PATH]`. ZIP retrieved 2026-12-09, sha256 `aa6146e3…dc858` (full hash in the generated headers).
- N-numbers come from the Aircraft entities themselves (`external_ids.faa`, plus `N…` tokens in name/notes/evidence keys); the registry only confirms them. Owner matching runs only on the registrants of the cited records, never the whole file (a whole-file sweep would act as a candidate feed, which ADR-006 forbids for SRC-018).
- **N908JE** (`lolita_express`): MASTER has it as Boeing 727-31 s/n 20115, airworthiness 1990-07-23, current registrant **Jet Assets Inc** (Cheyenne, WY), certificate issued 2024-09-17. Registered as `FAA-N908JE-2024-09-17` (registry_record) and cited `documentary` on `lolita_express`. DEREG has no record for this N-number or airframe, and DOCINDEX has no hit.
- [UNCERTAIN] The bulk ZIP only carries the current registrant, not ownership history. The Epstein-era registrant of N908JE does not appear anywhere in the files. Recovering it would need the FAA per-aircraft document records (aircraft records request), which is out of scope here. Nothing in the graph claims it from this source.
- Owners matched to graph entities: **none**. No owner evidence citations were added.
- Owners not in the graph (not raised as candidates): Jet Assets Inc (N908JE, current).
- Other tails checked, not attached to any entity (no Aircraft entity covers them):
  - N909JE: DEREG, Gulfstream G1159B s/n 151 (1974), last registrant Starbridge Landing Inc (Dover, DE), cancelled 2014-12-02, exported to Venezuela. The N-number is now reserved by Swankeeper Marine LLC (RESERVED.txt).
  - N212JE: not in MASTER or DEREG. Reserved by Joby Aero (RESERVED.txt, 2025-07-26).
  - N120JE: DEREG, a 2022 Cessna 172S (JEVA 120 LLC), cancelled 2023. It postdates 2019 and is unrelated.
- `"faa"` was not added to entity `sources` lists: no other ID overlay sets `sources`.
- Verified: `cue vet ./...`, `.kb` `cue vet -c=false .` and `build.sh` pass. Dangling evidence count unchanged at 311; the new citation resolves.
