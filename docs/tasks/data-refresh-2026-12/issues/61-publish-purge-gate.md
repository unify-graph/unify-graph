# 61 — Going public needs a GitHub purge or fresh repo first

Type: task
Status: done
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

## Comments

**2026-12-10 (agent, mth-peaceful-walrus):** done. `just publish-preflight [OWNER/NAME]` (`scripts/publish_preflight.py`), documented in `docs/agents/github-publish.md` and referenced from `CLAUDE.md` (Remotes).

- **Private SHA list.** It is `sensitive-shas.txt` next to the publish rules, extracted from the purge-request draft: 6 SHAs.
- **How it checks.** For a public repository it asks GitHub anonymously. For a private one it asks as the owner (gh token), because anonymous requests to a private repository return 404 for everything and prove nothing. Any status other than 404 is NO-GO.
- **First run, 2026-12-10:**
  - `unify-graph-archive-private`: NO-GO. All 6 SHAs are served, as expected, and it must stay private.
  - `unify-graph/unify-graph` (public): NO-GO on 1 of 6 (list line 3). That commit is part of the public `main` history, and its full history passes `publish_verify.sh` with 0 privacy findings across 342 commits and no outreach paths. The purge draft listed it as the old mirror's "former main", which is the scrubbed history the fresh repository was built from. So this is a false entry in the list, not a leak. Taking it off the list, which turns the check GO, is left to the maintainer.
- **Tests.** `test_publish_preflight` runs offline and is wired into `just check` and CI as `preflight-test`.

**2026-12-10, later:** the maintainer took the false entry (the public-history commit) off both the purge draft and `sensitive-shas.txt`, which now lists 5 SHAs. `just publish-preflight` reads GO for `unify-graph/unify-graph` (0 of 5 served) and NO-GO for `unify-graph-archive-private` (5 of 5 served, as the owner sees it).
