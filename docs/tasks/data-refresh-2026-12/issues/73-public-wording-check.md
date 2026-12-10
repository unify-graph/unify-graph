# 73 — Publish check for private wording in published docs

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Add a publish-time check against a private wordlist kept with the publish rules (outside the repository), so tracked docs can't carry terms that must stay off the public mirror; plus a short wording note in `docs/agents/`.

- The check runs over the tree being published (in `publish_verify.sh` or the privacy scan) and reports file:line only, never the matched term.
- The wordlist itself never enters the repository; only the code path that reads it does.
- The wording note: tracked docs describe what the tooling does; correspondence and other text for outside readers lives in the private drafts folder.

## Done when

- Publishing refuses when a tracked file contains a term from the private wordlist (reporting file:line, never the term)
- The wording note is linked from the agent docs
- `just check` passes
