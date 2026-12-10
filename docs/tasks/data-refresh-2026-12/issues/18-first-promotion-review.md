# 18 — First promotion review

Type: task
Status: done
Blocked by: 12, 17

Spec: [spec.md](../spec.md)

## What

Human review of `cue export .kb -e candidateQueue` (≤ 20), under ADR-004 as amended by ADR-007.

For each candidate:
- **Promote:** add the entity to `people.cue`/`organizations.cue` with cluster, aliases, `external_ids`, and ≥ 1 connection to an existing entity. Put the connection in `connection_details` with `confidence: "low"` unless a registered document backs it. Set the candidate to `promoted`, with `promoted_as`.
- **Reject or exclude:** set the status with a one-line reason.

Also go through undocumented entities first (ADR-007): keep each one, or demote it back to candidate with a reason.

An agent can prepare a review sheet per candidate (sources, counts, a proposed connection with a document ID) to speed this up; the decision stays human.

## Done when

- Queue empty or every item decided
- Promoted entities pass `cue vet` and appear in the graph view
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09: human decisions applied (branch `ticket/18-promotions`)

An agent prepared the review sheet. It has names, quotes and doc IDs and is kept outside the repo. The maintainer decided all 20 items on 2026-12-09. ADR-007 precondition: 0 of 135 entities were undocumented, so nothing needed a keep or demote decision first.

**Promoted (13).** Each one is a `Person` in `people.cue` with the cluster the sheet proposed. Links are in `connection_details`, each carrying the registered document that states it. A link is `medium` where that document states the relationship and `low` otherwise. Reverse `connections` were added on the linked entities. No aliases were added: none of the sheet's aliases appears in a registered document. `epstein_exposed` slugs come through the overlay sweep.

| entity | cluster | links (confidence, document) |
|---|---|---|
| `paul_morris` | banking | epstein (medium, HOC-staley), jp_morgan (medium, SFC), deutsche_bank (medium, HOC-kahn) |
| `stewart_oldfield` | banking | deutsche_bank, epstein (medium, SFC) |
| `harry_beller` | financial | epstein, darren_indyke, jp_morgan (medium, SFC); richard_kahn (medium, HOC-kahn) |
| `mary_erdoes` | banking | jp_morgan, epstein (medium, SFC); jes_staley (medium, HOC-staley); leon_black (low, SFC) |
| `jamie_dimon` | banking | jp_morgan (medium, SFC); jes_staley (medium, HOC-staley); epstein (low, HOC-staley) |
| `john_duffy` | banking | jp_morgan (medium, SFC); jes_staley (low, HOC-staley); epstein (low, SFC) |
| `larry_visoski` | staff | epstein (medium, HOC-groff) |
| `bella_klein` | staff | epstein, richard_kahn (medium, HOC-kahn) |
| `cecile_de_jongh` | staff | epstein (medium, HOC-kahn); richard_kahn (low, HOC-kahn) |
| `eileen_alexanderson` | financial | leon_black, epstein (medium, SFC) |
| `faith_kates` | unclassified | epstein (medium, HOC-groff) |
| `michael_wolff` | media | epstein (medium, HOC-groff); bill_gates (low, HOC-gates) |
| `sultan_ahmed_bin_sulayem` | unclassified | epstein (medium, HOC-groff); jp_morgan (medium, HOC-staley) |

Not added, per the sheet: Morris–southern_trust, Beller–couq_foundation, Kates–brunel and Kates–mc2_agency, and Visoski–lolita_express. The last rests only on a flight count, and no registered document backs it (ADR-005). For #20, `unclassified` was chosen over `political`: the documents call him an Emirati businessman, and `political` is defined as elected officials and political operatives.

**Evidence.** `house_oversight_sweep.py --offline` was re-run, so the transcripts' mentions of the new entities come from the generator. The export diff only adds entries, all for the 13. The Senate Finance files are hand-curated, so `mentions` and `evidence` entries were added by hand for the 7 entities the report names. All 13 are `documented`.

**Candidate records (`.kb/candidates.cue`).** The schema's documented mechanism was used. Each of the 13 hashed records was replaced by a plain record with `status: "promoted"`, `promoted_as`, `public_basis: "human_verified"` (ADR-011) and a reason, and their entries were dropped from the gitignored local file. `merge()` keeps promoted records and changes only `last_seen`. The sweep also drops their names at dedup now that they are entities. #6 was rejected in place, under its hash, with the reviewer's reason. A hashed reviewer decision keeps the hash and stays suppressed unless a new extraction source appears. Check: `candidate_sweep.py --date 2026-12-09` (offline) left both `candidates.cue` and the local file unchanged (`human_or_promoted_seen: 4`, `suppressed_seen: 1`, no pending record dropped).

**Left pending (6).** No status change. What is missing, from the sheet:
- `sha256:7ef0f02b…` (#4): identity not confirmed. The feed row and the documents may not be the same person.
- `sha256:1d5c9944…` (#7): no documented link to Epstein or to a flow.
- `sha256:b6501c68…` (#10): privacy hold. No ADR-011 public basis has been confirmed.
- `sha256:50087ad7…` (#13): identity not confirmed (namesake risk).
- `sha256:11785ea5…` (#14): no registered document identifies the person, so ADR-004 rule 3 cannot be met.
- `sha256:c80b1937…` (#18): identity not confirmed, and the only link is low.

**Counts.**

| | before (forgejo/main 462b024) | after |
|---|---|---|
| entities | 135 | 148 |
| connections | 487 | 549 |
| clusters | 18 | 19 (`unclassified` now in use) |
| documented | 135 | 148 |
| documents | 465 | 465 |

NetworkX: 12 communities (was 11) and a 93/148 mismatch (was 87/135). Community 0 holds 49 entities across 14 clusters, so the old "banking orbit" sentence in compare.html was replaced.

**Follow-ups.**
- Ticket 36: a person alias matched inside a longer organisation name. The same ticket records a second matcher case: in `house_oversight_sweep.py`, "Mr. X Y" and "X Y" tie, so X Y is dropped from `mentions`. That costs 15 entities 35 mentions today, Jamie Dimon in HOC-staley among them.
- The canonical gitignored `.kb/candidates.local.cue` in other worktrees still lists the 13 as hashed. After merge, drop those 13 entries, or copy this branch's local file. Otherwise `.kb` vet fails `_candidatesLocalCheck`.
- `senate_finance_evidence.cue`'s header predates this ticket. It lists report names that are not graph entities, two of the pending six among them.

**Status** stays `ready-for-human`. The 20 items are decided or left pending, but 6 are still pending. `candidateQueue` now holds those 6 plus 14 new items, so the Done-when ("queue empty or every item decided") does not hold yet.

**Code review** (two-axis review of the branch, standards and spec):
- Fixed: three link notes cited a registered document missing from that link's `evidence`. Those documents were added: HOC-band (wolff–epstein), the majority report (sulayem–epstein) and SFC (morris–deutsche_bank).
- Fixed: the pending-item lines above were reworded so they do not narrow anyone's identity.
- Kept, per the human decision to apply the sheet's proposed links: jamie_dimon–epstein (low) and michael_wolff–bill_gates (low). Their own notes say the document shows no relationship, so a reviewer may want to drop them. faith_kates–epstein is `medium` on one witness's understanding, as the sheet proposed.
- Open: jamie_dimon has no HOC-staley evidence and harry_beller none from HOC-kahn, although both documents name them. This is the honorific tie in ticket 36, and its fix will add them. The 13 records keep `nominated_by: "sweep"`, because the sweep raised them; the reviewer's decision is recorded in status, reason and public_basis.

**2026-12-09 (human, at merge):** dropped the two low links whose documents show no relationship (jamie_dimon–epstein, michael_wolff–bill_gates). Withheld candidate names found in older ticket files and the Senate Finance header were replaced with "[withheld candidate]" and added to the private publish scrub rules.

**2026-12-09 (human):** leaving the 6 pending was the decision for them; every queue item is decided. Done.
