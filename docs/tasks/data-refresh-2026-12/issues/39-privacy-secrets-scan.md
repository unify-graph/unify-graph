# 39 — Privacy and secrets scan

Type: task
Status: claimed
Claimed-by: mth-remote-session (2026-12-10; was ready-for-agent)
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
