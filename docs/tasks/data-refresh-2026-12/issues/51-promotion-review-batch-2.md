# 51 — Promotion review, batch 2

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Second human review of `cue export .kb -e candidateQueue` (≤ 20), same rules as ticket 18 (ADR-004 as amended by ADR-007, ADR-011, ADR-012, ADR-013). The queue now ranks candidates with a strong extraction (any source other than the Epstein Exposed feed and `doc:doj_ocr`) first; `weak_only` marks the rest. The 6 candidates ticket 18 left pending will reappear near the top: decide them again or note why they stay pending.

An agent prepares a review sheet outside the repo (names stay local): per candidate the sources with document IDs, a one-line identity from registered documents only, namesake risk, proposed links to existing entities with the backing document, cluster/type, and a recommendation. For `doc:doj_ocr`-only corroboration, say so and treat it as weak (ADR-013). The decision stays human.

For each candidate: promote (entity, links in `connection_details` with confidence and document, `promoted` + `promoted_as` + `public_basis: "human_verified"`), reject or exclude (one-line reason), or leave pending (what is missing).

## Done when

- Every queue item decided or explicitly left pending with a reason
- Promoted entities pass `cue vet` and appear in the graph view
- The privacy scan passes (no hashed name of a non-promoted candidate in a tracked file)
- `just check` passes

## Comments

### 2026-12-10: human decisions applied (branch `ticket/51-promotions`)

An agent prepared the review sheet (names, quotes, document IDs), kept outside the repo. The maintainer decided all 20 items on 2026-12-10. ADR-007 precondition: 0 of 148 entities were undocumented.

**Registered (2).** Two DOJ EFTA emails were registered by hand in `documents.cue` to back the identity of two people the sheet could tie to their Epstein Exposed rows only through unregistered documents: EFTA01453014 (2014, `david_mitchell`) and EFTA01811747 (2010, `steve_hanson`). Each ID was found in, and read from, the internal DOJ OCR corpus (ADR-013, Gemini text). Descriptions are our own one-line summaries. No dataset text is committed. `doj_rescan_mirror.py` was re-run against the pinned manifest, and both files were served by justice.gov at scan time.

**Promoted (16).** Each is a `Person` in `people.cue` with the sheet's cluster. Where the sheet offered two clusters, the first was used (`debra_black` family, `david_mitchell` financial, `deepak_chopra` unclassified). A link is `medium` where a registered document states the relationship and `low` otherwise. A link the sheet proposed that rests only on an unregistered document is staged under ADR-005: `low`, with no `rel_type` and no evidence. It is listed below as "staged". Reverse `connections` were added on the linked entities. No aliases were added.

| entity | cluster | links (confidence, document) |
|---|---|---|
| `paul_barrett` | banking | epstein, jp_morgan (medium, SFC + EFTA02387413); leon_black (low, SFC + EFTA01922351) |
| `debra_black` | family | leon_black (medium, HOC-black); southern_trust (medium, EFTA00027019); bank_of_america (low, SFC) |
| `vahe_stepanian` | banking | deutsche_bank (medium, EFTA01344990); epstein (low, EFTA01344990 + SFC); paul_morris (staged) |
| `brice_gordon` | staff | richard_kahn (low, EFTA02234771); epstein (staged) |
| `merwin_de_la_cruz` | staff | east_71st (low, HOC-kahn, first name only); epstein (staged) |
| `tazia_smith` | banking | deutsche_bank (medium, EFTA01344990); epstein (low, EFTA01344990 + SFC); paul_morris (staged) |
| `david_mitchell` | financial | epstein (medium, HOC-kahn + EFTA01453014); howard_lutnick (low, HOC-lutnick) |
| `steve_hanson` | unclassified | epstein (medium, EFTA01266268 + EFTA01811747) |
| `richard_barnett` | staff | epstein (medium, EFTA02731082 + EFTA01326054); maxwell (medium, EFTA02731082); east_71st (low, EFTA01326054, inferred) |
| `emad_hanna` | staff | epstein (medium, majority report); richard_kahn (medium, HOC-kahn); darren_indyke (medium, HOC-indyke); little_st_james (low, HOC-indyke) |
| `bebe_avdiu` | staff | darren_indyke (medium, HOC-indyke); epstein, lesley_groff (low, HOC-indyke) |
| `ariane_de_rothschild` | financial | epstein (medium, majority report + HOC-kahn); kathryn_ruemmler (medium, HOC-ruemmler + majority report); rothschild_geneva (low, majority report, inferred) |
| `noam_chomsky` | academia | epstein (medium, HOC-groff + EFTA02225716) |
| `jack_goldberger` | legal | epstein (medium, majority report + EFTA00007097); alfredo_rodriguez (low, EFTA01326054) |
| `martin_weinberg` | legal | epstein (medium, HOC-ruemmler + EFTA00018441) |
| `deepak_chopra` | unclassified | epstein (medium, HOC-black, one witness) |

Notes on these links:
- Vahe Stepanian and Tazia Smith: the sheet backed their `epstein` link with unregistered rows. It is backed instead by the registered Deutsche Bank deck (EFTA01344990), which names both on the coverage team and which SFC p.49 fn.174 identifies as being about Epstein.
- Ariane de Rothschild: the sheet backed `rothschild_geneva` with EFTA00027019, which does not name her. The majority report p.78, which states her role, is used instead.
- Richard Barnett: EFTA02731082 is cited by ID only, and his role comes from EFTA01326054. The `maxwell` link is `medium` on EFTA02731082 alone, as the sheet proposed. That document's existing description in `documents.cue` may need neutral wording now that it is cited for a staff member.
- Vahe Stepanian and Tazia Smith: their `epstein` links also cite SFC, since the report is what identifies the deck's client.
- Roles use only registered documents, so no profession is given where none of them states one.

Exposed slugs come from the overlay sweep (16 new, all exact name matches). `house_oversight_sweep.py --offline` was re-run, and its export diff only adds 30 mentions and citations, all for 11 of the new entities. Paul Barrett picks up HOC-staley, the questioner error from batch 1, as a mention. No link cites it. Senate Finance is hand-curated, so these were added by hand:
- `paul_barrett` and `debra_black` in the report's `mentions`.
- `paul_barrett` in the mentions of the fn.146-147 stubs.
- Their entity evidence.

All 16 are `documented`.

**Candidate records.** The ticket 18 mechanism was used, through the sweep's own `load_existing`/`write` functions:
- The 16 hashed records became plain `promoted` records, with `promoted_as`, `public_basis: "human_verified"` and a reason. Their entries were dropped from the local names file.
- Two of the 16 had `.kb/privacy-allowlist.cue` entries. A plain record no longer needs one, so those were removed.
- `sha256:3abda97c…` (#7) is `excluded` under its hash, with `excluded_class: "contact_list_only"` (ADR-004). Its only appearance in the cited extractions is a contact or phone list.
- The first offline re-run of `candidate_sweep.py --date 2026-12-09 --doj-ocr` dropped two pending hashed records outside this batch, `sha256:6694dc39…` and `sha256:7c613764…` (`pending_dropped_now_entity: 2`).
  - The sweep's entity dedup (`_match.py`, fuzzy pass) now matches each of them to one of the new entities.
  - Neither record is shown to be the same person. If they are namesakes, the fuzzy dedup is too loose, so this is worth a look under ticket 36.
  - The sweep's output was kept. A second re-run left `candidates.cue` and the local file unchanged.

**Left pending (3).** No status change:
- `sha256:b6501c68…` (#1): privacy hold. No ADR-011 public basis has been confirmed.
- `sha256:61fe58b8…` (#14): the person's role is not established by a registered document.
- `sha256:c44f4bdc…` (#20): no registered document backs a link beyond a weak one.

**Counts.**

| | before (forgejo/main 5f442c0) | after |
|---|---|---|
| entities | 148 | 164 |
| connections | 545 | 619 |
| documented | 148 | 164 |
| documents | 482 | 484 |

NetworkX: 14 communities (was 12) and a 98/164 mismatch (was 90/148). Community 0 holds 53 entities across 14 clusters.

**Follow-ups.**
- Four staged links can be raised to documented ones once a document is registered: vahe_stepanian–paul_morris, tazia_smith–paul_morris, brice_gordon–epstein and merwin_de_la_cruz–epstein.
- The private publish scrub rules still list six of the promoted names. They must come out before the next `just publish-github`, or the scrub will rewrite the promoted entities.

**Code review** (two-axis review of the branch, standards and spec):
- Fixed: two Richard Barnett notes described what EFTA02731082 says. They now give only its ID.
- Fixed: the Stepanian and Smith `epstein` links now cite SFC, which identifies the deck's client.
- Fixed: four roles stated a profession or a staff role that no registered document gives. They now say only what the documents state.
- Kept, for the human to decide:
  - richard_barnett–maxwell stays `medium` on EFTA02731082 alone, as the sheet proposed.
  - The two pending records the sweep's dedup dropped stay dropped. Restoring them would leave `candidates.cue` short of a fixed point.
  - The four staged links stay in place.
  - Paul Barrett's generated HOC-staley evidence is the batch-1 questioner error. Fixing it needs a sweep override, since the file is generated.
