# 39 — Privacy and secrets scan

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Withheld candidate names (ADR-011) reached tracked files three times on 2026-12-09 (old ticket notes and the Senate Finance header, then ticket 25), the first ticket-17 sweep committed plain names, and agents ran `git grep duck.com` by hand 3+ times. Nothing automated catches any of it.

Add one scan script, run by the pre-commit hook (staged content), by `just check` (tracked tree) and by `scripts/publish_verify.sh` (published history). It fails on:
- any name that is hashed in `.kb/candidates.cue`, resolved through the local names file when it is present (skip with a note when it is absent). Human-approved exceptions live in a small tracked allowlist that stores each approved name's key_hash, never the name, with a one-line reason (for example the 9 CourtListener parties approved 2026-12-09);
- `@duck.com` addresses, `*_TOKEN=`/`*_KEY=` assignments with a value, and any value found in `~/.config/unify-graph/*.env` (compare hashes; never print the secret);
- a staged `.kb/candidates.local.cue`.

Report counts and file:line only, never the matched name or secret. Add a CUE rule in `.kb`: a candidate committed with a plain `name` must carry `public_basis`.

## Done when

- Tests on synthetic data cover each failure class and the allowlist
- The scan runs in pre-commit, `just check` and the publish verifier
- The current tree passes with the allowlist
- `just check` passes

## Comments

**2026-12-09:** filed from the ticket 06 retro (findings from two sessions).

**2026-12-10 (branch ticket/39-privacy-scan):** `scripts/privacy_scan.py` (modes `staged`, `tree`, `rev <rev>`) runs in pre-commit (`check-fast` → `privacy-staged`), `just check` (`privacy-test`, `privacy-check`), CI and `scripts/publish_verify.sh`. `.kb/privacy-allowlist.cue` holds the 9 CourtListener parties (key_hash + reason; kb-vet checks each names a committed, unprotected hashed record). Two old notes (tickets 11, 19) now read "[withheld candidate]" (ticket 18 precedent). Not done: with the local names file the tree still has 36 withheld-name hits, all in data or code files, which need a maintainer decision (allowlist, withhold, or promote): `documents.cue` (1), `flows.cue` (1), `temporal.cue` (1), `scripts/discover.py` (3), `scripts/discover2.py` (8), `scripts/wikidata_enriched.json` (22). `just privacy-check` lists them; `--show-hashes` adds the key_hash for allowlisting. The published copy (`just publish-github`, measured on 35d51ce) has 59 hits in history and fails the verifier. Editing the tree does not clear history: a hash clears there only if it is allowlisted or covered by a replace-text rule. (Separately, the existing verifier reports replace-text rule 7 matching once in the published copy.) CUE rule: the existing `_basisPresent` already requires `public_basis` on plain sweep records; human nominations (ADR-008) stay exempt, now covered by negatives in `test_schema.KbPrivacy`.

**2026-12-10 (maintainer decisions on the 36 tree hits):** allowlisted 23 public figures or role holders (16 behind the Wikidata enrichment hits, 3 in hand-curated graph files, 4 in the discover scripts), reason "public figure or public role; named in Wikidata or in the hand-curated record; approved 2026-12-10". Removed six accusers' names from the discover scripts' search lists (not allowlisted; no other tracked file has them). Withheld one name in `scripts/wikidata_enriched.json` as "[withheld candidate]" (not allowlisted). The allowlist now has 32 entries. After rebasing on 15ef263 (ticket 36), `privacy_scan.py tree` reports 1 new finding, `scripts/test_match.py:49` (a hashed candidate name in a ticket-36 test fixture), which needs a maintainer decision before this ticket is done.

**2026-12-10 (maintainer):** 5 more public figures allowlisted (4 named in EFTA citations in an old ticket-19 note, 1 in a ticket-36 test fixture). Tree scan clean; Done.
