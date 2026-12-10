# 79 — _match.normalize glues words joined by an em/en dash

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Found by the second ticket 25 implementation (branch `ticket/25-courtlistener-resweep-b`): `_match.normalize` turned "Giuffre—a" into "giuffrea", so a name right before an em dash was never found in document text. An ASCII hyphen became a space ("giuffre a"), but `_ascii()` folds non-ASCII text with `encode("ascii", "ignore")`, which dropped em and en dashes outright before the punctuation regex could turn them into separators. Every sweep that matches names in text through `_match` was affected.

- Treat Unicode dash punctuation (category Pd) as a word separator, the same as an ASCII hyphen.
- Keep the other behaviour: a curly apostrophe is still dropped ("O’Neil" → "oneil"), and diacritics still fold.

## Done when

- "Giuffre—a" normalises to "giuffre a", and a name before an em dash is found in text
- `just check` passes

## Comments

### 2026-12-10 — done

- `scripts/_match.py` `_ascii()`: characters in Unicode category Pd become spaces before the NFKD/ASCII fold.
- `scripts/test_match.py` `UnicodeDashes`: em dash, en dash, the same result as an ASCII hyphen, a name before an em dash found in text, and guards for the curly apostrophe and diacritics. Red before the fix (4 of 6 failing), green after. `just match-test` (37) and `_match.py --selftest` pass.
- **Not changed on purpose:** `candidate_sweep.key_of`, the candidate key recipe in the `.kb/candidates.cue` header, has its own inline fold and still drops dashes. Changing it would re-key existing hashed candidates, so it stays as written. No stored keys or hashes depend on `_match.normalize`.
- Sweeps are not re-run here. A rerun of a text-matching sweep may now find names it missed next to em/en dashes, and those go through the usual review.
