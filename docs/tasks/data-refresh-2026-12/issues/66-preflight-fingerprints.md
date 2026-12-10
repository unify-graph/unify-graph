# 66 — Preflight names SHAs by fingerprint, not list line

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

From ticket 61's follow-up. `publish-preflight` named a served SHA only by its line in the private list. Between that report and the maintainer's decision, someone else edited the list. An agent then edited "line 3", which by then held a different, genuinely sensitive SHA. A recount caught it and the list was restored from a backup.

- Output names each SHA by a fingerprint: `fp:` plus 10 hex characters of sha256 over a fixed prefix and the SHA. It is stable across edits to the list. It is not a SHA prefix, so GitHub can't resolve it. The line number is kept only as a hint.
- `just publish-preflight-list` prints line → fingerprint, with no network.
- `--fp-of` reads SHAs on stdin and prints their fingerprints, so an agent can confirm which entry is which without a SHA ever being printed.
- `docs/agents/github-publish.md` says to find an entry by fingerprint before editing.

## Done when

- Served and unknown entries are reported by fingerprint; no SHA is printed (`test_publish_preflight`)
- The list and `--fp-of` modes work offline
- `just check` passes
