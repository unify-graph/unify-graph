# Publishing to GitHub

`origin` is the public GitHub mirror. `forgejo` is the primary remote, and its history still holds private material (outreach drafts, pre-scrub commits).

## Publishing main

Use `just publish-github` only. It rewrites a copy of `forgejo/main` with the private rules in `~/.config/unify-graph/publish/`, verifies the result with `scripts/publish_verify.sh` (the privacy scan, and the private wordlist `private-terms.txt` over the published tree when that file exists; see [`public-wording.md`](public-wording.md)), checks that the copy still works, and prints the push command. A human runs the push.

**The copy must pass its own checks (ticket 94).** The replace rules rewrite code and test fixtures as well as text, so after `publish_verify.sh` the copy runs `just check-published` through `scripts/publish_check_copy.sh`, set up like a public clone: the shared venv, but no names file, shared caches, publish rules or other config. `check-published` is every check in `just check` that passes there; its recipe comment lists what it leaves out and why. A failure names the failing checks, prints no push line, and leaves the copy for inspection. Fix the rule (or the code it matched), not the check. The GitHub Pages workflow runs the same recipe before its build. The pre-push hook refuses anything else sent to GitHub (ticket 33).

**Rewriting published history needs approval (ticket 86).** Last, `publish-github` fetches the published `main` and compares it with the copy (`scripts/publish_ff_check.sh`). When the copy fast-forwards it, or nothing is published yet, it prints a `--force-with-lease=main:<published sha>` push line. When it doesn't, it prints `REWRITES PUBLISHED HISTORY: needs maintainer OK` and how many published commits would become unreachable, exits non-zero, and leaves the copy for inspection. An agent stops there and reports. Only with the maintainer's explicit approval does anyone push that copy, with `UNIFY_ALLOW_REWRITE=1` set in the environment: without it the pre-push hook refuses any push to `main` that does not fast-forward GitHub's current `main`. The variable skips only that check; every other publish check still runs.

## Before a repository is made public, and to confirm one is still safe

GitHub keeps unreachable objects from earlier pushes (deleted branches, rewritten history) and serves them by commit SHA once a repository is public. `publish_verify.sh` and `privacy_scan.py rev` only see history reachable from the pushed ref, so they can't catch this. Run:

    just publish-preflight [OWNER/NAME]     # default: the origin repository

It asks GitHub for every SHA in the private list `~/.config/unify-graph/publish/sensitive-shas.txt` and answers GO or NO-GO.
- **Public repository:** the requests are anonymous, the way a visitor would see it.
- **Private repository:** the requests use the owner's gh token (`gh auth token --user OWNER`, or `GH_TOKEN`). Anonymous requests to a private repository return 404 for everything, which proves nothing.
- **Any status other than 404** (served, rate-limited, or a network error) is NO-GO.
- **Output:** counts and fingerprints (`fp:` plus 10 hex characters, a hash of the SHA, not a SHA prefix), with the current list line as a hint. Never a SHA.
- **Visibility:** the tool never changes it. That stays a human decision.

The list holds commits that must never be served: pre-scrub history, and commits that touched outreach drafts. A commit in the published, scrubbed history doesn't belong there. Deciding whether an entry is sensitive is a human call. To change an entry, find it by fingerprint, not by line number: line numbers shift when someone else edits the list. `just publish-preflight-list` maps lines to fingerprints, and `git rev-parse REV | python3 -I scripts/publish_preflight.py --fp-of` gives the fingerprint of a commit you hold. Confirm the two match before editing (ticket 66).

## The two safe routes for a repository that ever held sensitive history

1. **Purge, then verify.** Ask GitHub Support for a sensitive-data removal, listing the SHAs and paths; the draft request lives outside the repo, under `a private directory outside the repo/drafts/`. Once GitHub confirms, run `just publish-preflight OWNER/NAME` and expect GO.
2. **Fresh repository.** Create a new repository that has never received that history and push a `just publish-github` copy to it. Keep the old one private, or delete it. The public `unify-graph/unify-graph` was made this way on 2026-12-10; the old mirror was renamed and must never be made public.
