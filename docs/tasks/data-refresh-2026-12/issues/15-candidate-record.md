# 15 — Candidate record

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

ADR-006. Create `.kb/candidates.cue` (package `kb`) with the `#Candidate` schema from the spec.

- `reason` is required unless status is `pending`; enforce it in CUE.
- Seed it with the four human nominations from Oversight transcripts (ADR-008): Ted Waitt, Doug Band, Hillary Clinton, Tova Noel. Use `nominated_by: "human"`, `status: "pending"`, and set `extractions` to whatever is known: Exposed slug, rhowardstone slug, Duggan EFTA ID.
- Add a `kb` export view `candidateQueue`: pending candidates sorted by number of extractions (descending), then doc_count, capped at 20, human nominations included.

## Done when

- `cue export .kb -e candidateQueue` lists the four nominations
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Pending decisions (2026-12-09)

Don't implement until these are settled under ticket 03 Comments:

1. **Privacy of excluded records:** this repo pushes to GitHub and Pages. Should `excluded` records for victims and minors live in a gitignored local file, or be stored only under a non-reversible key?
2. **rhowardstone v6 is leads-only** (reported by the source-catalog session as a user decision): can v6 names still count as an extraction toward ADR-004 rule 2, or only as a lead?

## Resolved (2026-12-09, ADR-009)

1. Protected exclusions (victims not publicly self-identified, minors) are committed only as a salted hash. The name and salt go in a gitignored local file; add it to `.gitignore`.
2. rhowardstone v6 is a **lead**, not an extraction. Record it in a `leads` field, not in `extractions`, and don't count it toward ADR-004 rule 2.

## Comments

### 2026-12-09 — implemented (branch ticket/15-candidate-record)

- `.kb/candidates.cue` (package `kb`): `#Candidate` per spec, plus `excluded_class` (ADR-004 classes). `candidates` map is keyed by `key`. Rules are hard conflicts, so `cue vet -c=false` catches them:
  - `reason` required unless `pending`; `excluded_class` required iff `excluded`; `promoted_as` required when `promoted`.
  - `extractions` may not use lead-only sources (`rhowardstone_v6`, `opensanctions`); those go in `leads`, which `candidateQueue` never counts.
  - Protected classes (`victim_not_self_identified`, `minor`): `key` = map key = `key_hash` (`sha256:<hex>`), `reason` = class token, extraction values hashed, and `name`, `leads`, `proposed_connection`, `promoted_as` are forbidden. Non-protected records need `name` and a normalised snake_case `key`.
  - Key normalisation and hash recipe are documented in the file header for ticket 17: `key_hash = "sha256:" + hex(SHA-256(salt + ":" + key))`; protected extraction value `= "sha256:" + hex(SHA-256(salt + ":" + source + ":" + value))`.
- Local file `.kb/candidates.local.cue` (gitignored) holds `_candidatesLocal: {salt, protected: {hash: {name, key}}}`. When present, CUE recomputes each hash and fails on mismatch; defaults to empty when absent.
- Seeded Ted Waitt, Doug Band, Hillary Clinton, Tova Noel: `pending`, `nominated_by: "human"`, `extractions: {}` (none verified; ticket 17 fills them).
- `candidateQueue`: pending, sorted by extractions desc, doc_count desc (default 0), key asc; cap 20.

Verification:
- `(cd .kb && cue vet -c=false .)` OK; `cue export . -e candidateQueue` → doug_band, hillary_clinton, ted_waitt, tova_noel.
- Negatives (temp file, removed), all exit 1: rejected without reason (`_reasonPresent: conflicting values false and true`); protected excluded with name (`explicit error (_|_ literal)`); protected with plain key; protected with plain slug extraction; `rhowardstone_v6` in extractions; excluded without class; protected with free-text reason; local file whose key does not match the hash.
- Positives exit 0: valid protected record; rejected record with a v6 lead; protected record + local file with matching hash (export contains no plain name).
- `git check-ignore -v .kb/candidates.local.cue` → `.gitignore:45`. Root `cue vet ./...` OK; `./build.sh` OK. `build.sh` does not read `.kb`, and nothing outside `.kb` declares `package kb` (ADR-003).
- Note: temp CUE files named `*_test.cue` are skipped by the loader; use another name for negative checks.
- `.kb/cue.mod/module.cue` left at `language.version: v0.15.4` (ticket 07 owns the bump).
