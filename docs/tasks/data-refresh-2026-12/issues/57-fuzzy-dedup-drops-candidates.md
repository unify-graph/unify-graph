# 57 — Fuzzy dedup drops pending candidates without review

Type: task
Status: claimed
Claimed-by: mth-peaceful-walrus (2026-12-10; was ready-for-agent)
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Found while applying ticket 51 (2026-12-10). After 16 promotions, an offline `candidate_sweep.py --date 2026-12-09 --doj-ocr` re-run removed two pending hashed records outside that batch, `sha256:6694dc39…` and `sha256:7c613764…`. The sweep's fuzzy dedup matched each to a newly promoted entity (one-letter spelling differences of an entity's name), so they vanished from `candidates.cue` with no human decision. They may be spelling variants of the same people or namesakes; nobody checked. One of the two also carries an `epstein_exposed` extraction whose slug belongs to a different person, which looks like a record-merge bug.

Wanted:
- A candidate that fuzzy-matches an entity is not deleted. It gets a reviewable state (e.g. kept pending with a `possible_duplicate_of: <entity id>` field, or moved to a dedup-review list) and stays until a human merges it into the entity as an alias or keeps it apart. Exact and alias matches may still drop as today.
- Find why one record's `epstein_exposed` slug belongs to another person; fix the cause and the record.
- Restore the two records from the canonical names-file backups (`a private directory outside the repo/names-backups/`), in the new reviewable state. Never write their names in tracked files or commit messages.
- Tests with synthetic data: a one-letter variant is flagged, not dropped; an exact match still drops; a re-run is a no-op.

## Done when

- The two records are back and flagged for review; a re-run leaves `candidates.cue` unchanged
- The slug mix-up is explained and fixed
- The privacy scan passes; `just check` passes
