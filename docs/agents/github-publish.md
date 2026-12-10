# Publishing to GitHub

`origin` is the public GitHub mirror. `forgejo` is the primary remote, and its history still holds private material (outreach drafts, pre-scrub commits).

## Publishing main

Use `just publish-github` only. It rewrites a copy of `forgejo/main` with the private rules in `~/.config/unify-graph/publish/`, verifies the result with `scripts/publish_verify.sh` and the privacy scan, and prints the push command. A human runs the push. The pre-push hook refuses anything else sent to GitHub (ticket 33).

## Before a repository is made public, and to confirm one is still safe

GitHub keeps unreachable objects from earlier pushes (deleted branches, rewritten history) and serves them by commit SHA once a repository is public. `publish_verify.sh` and `privacy_scan.py rev` only see history reachable from the pushed ref, so they can't catch this. Run:

    just publish-preflight [OWNER/NAME]     # default: the origin repository

It asks GitHub for every SHA in the private list `~/.config/unify-graph/publish/sensitive-shas.txt` and answers GO or NO-GO.
- **Public repository:** the requests are anonymous, the way a visitor would see it.
- **Private repository:** the requests use the owner's gh token (`gh auth token --user OWNER`, or `GH_TOKEN`). Anonymous requests to a private repository return 404 for everything, which proves nothing.
- **Any status other than 404** (served, rate-limited, or a network error) is NO-GO.
- **Output:** counts and list line numbers only, never a SHA.
- **Visibility:** the tool never changes it. That stays a human decision.

The list holds commits that must never be served: pre-scrub history, and commits that touched outreach drafts. A commit in the published, scrubbed history doesn't belong there. Deciding whether an entry is sensitive is a human call.

## The two safe routes for a repository that ever held sensitive history

1. **Purge, then verify.** Ask GitHub Support for a sensitive-data removal, listing the SHAs and paths; the draft request lives outside the repo, under `a private directory outside the repo/drafts/`. Once GitHub confirms, run `just publish-preflight OWNER/NAME` and expect GO.
2. **Fresh repository.** Create a new repository that has never received that history and push a `just publish-github` copy to it. Keep the old one private, or delete it. The public `unify-graph/unify-graph` was made this way on 2026-12-10; the old mirror was renamed and must never be made public.
