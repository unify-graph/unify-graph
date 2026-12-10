# 61 — Going public needs a GitHub purge or fresh repo first

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Publish preflight. GitHub may retain unreachable objects from earlier pushes (deleted branches, rewritten history) and serve them by commit SHA once a repository is public. `scripts/publish_verify.sh` and `privacy_scan.py rev` only see history reachable from the pushed ref, so they cannot catch this.

- Add `just publish-preflight` (or a mode of `publish-github`) that reads a private list of SHAs kept outside the repository, requests each one anonymously from GitHub, and reports go or no-go. It refuses while any returns 200.
- Document the two safe routes for a repository that ever held sensitive history: a GitHub Support sensitive-data purge (then verify the SHAs 404), or publishing to a new repository that never received that history.
- Tooling only reports; it never changes repository visibility.

## Done when

- The preflight reports no-go while any listed SHA is reachable anonymously, and go once all return 404
- The safe routes are documented where agents read them
- `just check` passes
