# 91 — Port the GitHub front end and analysis sweep to Forgejo main

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Forgejo was unreachable on 2026-12-10 from about 17:00, so the front end and analysis sweep was done as ten pull requests on the GitHub mirror, plus the `sweep/handoff` branch that records it (`docs/tasks/frontend-analysis-sweep-2026-12/`). The mirror's history is rewritten at publish, so GitHub `main` shares no commits with Forgejo `main` and cannot be merged.

- Apply the sweep as one diff, from the GitHub commit the sweep started on (`c7b9528`, the published form of Forgejo `178da4b`) to the tip of `sweep/handoff`, onto Forgejo `main`.
- Keep Forgejo's own version of the lines the publish rewrite changes.
- Run the full `just check` on the result, including the three recipes that never ran under `just`: `analyze-test`, `check-parity`, `entity-pages-test`.

Ticket 90 (site review fixes) was being filed when the machine went down; its reservation is held by the session that crashed. Its views (connection evidence, FEC, corpus) are not part of this port.

## Done when

- The sweep is on a Forgejo branch, and the tree matches GitHub `sweep/handoff` except for the publish-rewritten files and Forgejo's commits since `178da4b`
- `just check` passes
- Landed with `just land`

## Comments

**2026-12-11.** Diff applied with `git apply -3` (54 files; no conflicts, `justfile` and `.gitignore` merged). Every file that still differs from GitHub `sweep/handoff` is either one the publish rewrite changed or one Forgejo changed since `178da4b`.

**2026-12-11.** Landed. Follow-ups outside this ticket: rebase tickets 84 and 76 (tier-2 batch 1) onto the new main before landing them; the open items in `docs/tasks/frontend-analysis-sweep-2026-12/README.md` are not ticketed yet.
