# 104 — Publish Forgejo main to GitHub after the sweep port

Type: task
Status: ready-for-human
Blocked by: —

Spec: [spec.md](../spec.md)

## What

The sweep was merged on the GitHub mirror as ten pull requests and ported to Forgejo as ticket 91. The published history is rewritten at publish time, so the next `just publish-github` builds a copy that holds the sweep's content but not GitHub's pull-request merge commits. The ticket 86 guard will then refuse the push as a rewrite of published history.

- Confirm with `just publish-github` that the copy is not a fast-forward of GitHub `main`, and compare its tree with GitHub `main` (only Forgejo's later work should differ).
- The maintainer approves the rewrite, or chooses another route.
- After publishing, delete the `sweep/*` branches on GitHub (all merged, plus `sweep/handoff`, whose content is on Forgejo).
- Entity pages stay `noindex`; making them indexable is a separate decision about exposure of the people named.

## Done when

- GitHub `main` matches the published copy of Forgejo `main`
- No `sweep/*` branches remain on GitHub
