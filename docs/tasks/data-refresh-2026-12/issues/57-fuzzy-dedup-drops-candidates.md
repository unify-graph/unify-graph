# 57 — Fuzzy dedup drops pending candidates without review

Type: task
Status: done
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

## Comments

**2026-12-10, branch `ticket/57-dedup-review`.** Done-when holds except the privacy scan, which waits on a maintainer decision (below).

**Cause.** The sweep dropped a candidate on any entity match, fuzzy included, at two places: intake (`sweep()`, `drop_entity_name`) and the final pass of `merge()` (`pending_dropped_now_entity`). Both records fuzzy-matched an entity promoted in ticket 51 (one at 0.93, one at 0.92), so intake dropped them and the final pass removed the committed records.

**Fix.** `entity_dedup()` in `scripts/candidate_sweep.py` returns a verdict. An exact or alias match, or a tie in the exact tier, still drops. A fuzzy match (a fuzzy tie flags the smallest entity id) keeps the record pending with `possible_duplicate_of`:
- on a plain record, the entity id;
- on a hashed one, `sha256(salt:possible_duplicate_of:<entity id>)`, with the plain id in the local names file.

`kb-vet` recomputes the hash. The sweep never sets the field on human, promoted, rejected or excluded records, and clears it when the match goes away. `nickname_of_entity` still drops (1 rhowardstone record this run); it is a separate heuristic and out of scope here.

**Review.** `cue export . -e candidateDuplicates` in `.kb` lists the flagged pending records, uncapped, because they rarely rank in `candidateQueue`'s top 20. Same person: add the name as an alias of the entity, and the next sweep drops the record. Different person: promote or reject as usual.

**Tests.** `scripts/test_candidate_dedup.py` (in `just match-test`, synthetic names) covers:
- a one-letter variant is flagged at intake and in the final pass;
- exact and alias matches still drop;
- the flag is cleared when the match goes away;
- decided records are never flagged;
- a hashed record renders only the hash;
- a fuzzy tie flags the smallest id;
- a second run is a no-op.

`test_schema.KbPrivacy` has four new cases: a hashed pointer passes on a hashed record, a plain id on a hashed record fails, an entity id passes on a plain record, and a malformed id fails.

**Records.** `candidate_sweep.py --date 2026-12-09 --doj-ocr` (offline, canonical names file) recreated `sha256:6694dc39…` and `sha256:7c613764…` through the sweep's own write path. Both are pending with `possible_duplicate_of`, and their key and extraction hashes are the ones committed before ticket 51. Their local entries match the last backup (name, key, extractions, leads, counts). The run surfaced 8 more fuzzy-matched records that intake had dropped before, none previously committed: 6 hashed and 2 plain (Exposed public category). That is 10 flagged in all, with 0 fuzzy ties, and records went from 1928 to 1938. A second run, and two more after the rebase on `forgejo/main` 15324dc, printed `unchanged` for both files.

**Slug mix-up: false alarm.** The report came from a lookup window that ran past the record into the next one. `sha256:6694dc39…` has never had an `epstein_exposed` extraction in any backup. `sha256:7c613764…`'s slug is the Exposed row filed under its own name: Exposed has two rows here, one per spelling. No data or merge bug, so no code change.

**Waiting on a maintainer.** `privacy_scan.py tree` reports 4 withheld-name findings for 3 of the newly surfaced hashed records: `sha256:ae783002…` (2), `sha256:e387bbe4…` and `sha256:e6bbd9d8…`. Their names already appear in plain text in older tracked files, as misspellings or variant spellings of public entities. Clearing them takes a human decision (allowlist entries, or another resolution), so this branch does not touch them. Every other `just check` step passes. CI skips this check because it has no local names file.

**Review fixes (same day).**
- `kb-vet` now also fails when a committed hashed pointer has no plain id in the local file.
- A test now re-runs a record flagged in the final pass.
- `GLOSSARY.md` defines *possible duplicate*.
- `docs/agents/local-names-file.md` notes that the local file holds the plain ids.
- The `candidates.cue` header notes that a pointer hash links the records flagged against one entity to each other.

Open follow-ups, not done here:
- `nickname_of_entity` still drops without review.
- A hashed pending record that a human marks `nominated_by: "human"` is rewritten by the sweep. The keep-apart path is now `kept_apart_from` (below).
- ADR-004 rule 1 has no amendment note for the exact-versus-fuzzy split.

**Maintainer decisions applied (2026-12-10).** Of the 10 flagged records:
- **Rejected, 7.** They stay hashed, with reason "spelling variant of <entity id>" and no aliases added: `sha256:0c0ba082…`, `sha256:e6bbd9d8…`, `sha256:6694dc39…`, `sha256:7c613764…`, `sha256:ae783002…`, `sha256:b0849b2a…`, `sha256:e387bbe4…`.
- **Kept apart, 1.** `sha256:84eeff82…` is a different person. Its flag is removed, and the new `kept_apart_from` field records the entity it was ruled out against: hashed in the committed record, plain id in the local file, recomputed by kb-vet. The sweep never re-flags the record against that entity, but still flags it against any other similar entity. It stays an ordinary pending candidate.
- **Still flagged, 2.** The 2 plain records (Exposed public category) stay flagged. Each matches a different public person with a similar name, so neither is a spelling variant. `candidateDuplicates` now lists only these 2.
- **Allowlisted, 3.** `sha256:ae783002…`, `sha256:e387bbe4…` and `sha256:e6bbd9d8…` are in `.kb/privacy-allowlist.cue`. `privacy_scan.py tree` reports 0 findings.

**Local values on decided records.** The first sweep after the rejections removed 4 rejected records' `doc:doj_ocr` plain values from the local file. `doc:*` corroboration is searched for pending candidates only, so it came back empty for them, while their committed hashes were kept. `merge()` now keeps the earlier local extraction values on a decided hashed record. The names file was restored from the sweep's own pre-write backup, and the sweep was re-run.

**Re-runs.** Two offline runs of `candidate_sweep.py --date 2026-12-09 --doj-ocr` both printed `unchanged` for `candidates.cue` and the names file. Pending: 1899. Records: 1938.

**Tests.** New tests cover:
- a keep-apart record stays unflagged and unchanged on re-run, seen and unseen;
- a different similar entity still flags it;
- plain keep-apart ids;
- a rejected record keeps its local values;
- two schema cases for `kept_apart_from`.

Status `done`:
- the records are back, and the reviewed ones are decided;
- re-runs are no-ops;
- the slug report was a false alarm;
- the privacy scan and `just check` pass.
