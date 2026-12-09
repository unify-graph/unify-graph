# 17 — Candidate sweep

Type: task
Status: ready-for-agent
Blocked by: 11, 15, 16

Spec: [spec.md](../spec.md)

## What

ADR-004/006. New `scripts/candidate_sweep.py` that writes `.kb/candidates.cue`.

Steps, in order:
1. Inputs: Epstein Exposed persons (from ticket 16's cache) and the rhowardstone v6 person registry (IDs and names only; no connections, per ADR-008). DugganUSA EFTA hits are corroboration only.
2. Normalise each name with the shared helper. Drop matches on existing names/aliases. Drop surname-only and redacted names. Also flag excluded classes the data can show (e.g. rhowardstone victim/minor tags if present) as `excluded`, with the reason.
3. Merge across sources on the normalised key and fill `extractions`. Pull doc/flight counts where the source gives them.
4. Keep existing `rejected`/`excluded` records. Re-open one to `pending` only if a new extraction source or a new document appears.
5. Never touch `promoted` records or human nominations except to update `last_seen`.
6. Write deterministically (sorted keys).

Record the pool sizes in Comments: raw counts per source, after dedup, overlap, and pending with ≥ 2 extractions. The overlap is still unmeasured (ticket 03 facts).

## Done when

- `candidates.cue` generated; a second run is a no-op
- [withheld candidate] and Larry Visoski appear with 2+ extractions; 'Trump', 'Wexner', 'Prince Andrew' do not appear
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Pending decisions (2026-12-09)

Don't implement until these are settled under ticket 03 Comments:

1. **Privacy of excluded records:** this repo pushes to GitHub and Pages. Should `excluded` records for victims and minors live in a gitignored local file, or be stored only under a non-reversible key?
2. **rhowardstone v6 is leads-only** (reported by the source-catalog session as a user decision): can v6 names still count as an extraction toward ADR-004 rule 2, or only as a lead?

## Resolved (2026-12-09, ADR-009)

1. Protected exclusions (victims not publicly self-identified, minors) are committed only as a salted hash. The name and salt go in a gitignored local file; add it to `.gitignore`.
2. rhowardstone v6 is a **lead**, not an extraction. Record it in a `leads` field, not in `extractions`, and don't count it toward ADR-004 rule 2.

### 2026-12-09 — reopened (ADR-011)

The first sweep (branch `ticket/17-candidate-sweep`, 637490d) found 0 candidates with 2 extractions and committed names in plain text. It is **not merged**. Rework per ADR-011: corroboration from held document text plus a bounded DugganUSA query, extractions filled on human nominations, and hashes by default for every candidate not verified as a public figure.
